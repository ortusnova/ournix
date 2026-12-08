use crate::catalog::DiskRoleSpec;
use anyhow::{bail, Result};
use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};
use std::fs;
use std::path::Path;
use std::process::Command;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BlockDevice {
    pub name: String,
    pub path: String,
    pub size_bytes: u64,
    pub model: String,
    pub vendor: String,
    pub serial: String,
    pub transport: String,
    pub rotational: bool,
    pub removable: bool,
    pub by_id_links: Vec<String>,
}

impl BlockDevice {
    pub fn preferred_path(&self) -> String {
        self.by_id_links
            .first()
            .cloned()
            .unwrap_or_else(|| self.path.clone())
    }
}

#[derive(Debug, Deserialize)]
struct LsblkOutput {
    blockdevices: Vec<LsblkDevice>,
}

#[derive(Debug, Deserialize)]
struct LsblkDevice {
    name: String,
    path: String,
    #[serde(default)]
    size: u64,
    #[serde(default)]
    model: Option<String>,
    #[serde(default)]
    vendor: Option<String>,
    #[serde(default)]
    serial: Option<String>,
    #[serde(default)]
    tran: Option<String>,
    #[serde(default)]
    rota: Option<bool>,
    #[serde(default)]
    rm: Option<bool>,
    #[serde(rename = "type")]
    dev_type: String,
}

fn collect_by_id_map() -> HashMap<String, Vec<String>> {
    let mut map: HashMap<String, Vec<String>> = HashMap::new();
    let by_id_dir = Path::new("/dev/disk/by-id");
    if let Ok(entries) = fs::read_dir(by_id_dir) {
        for entry in entries.flatten() {
            let p = entry.path();
            let name = entry.file_name().to_string_lossy().to_string();
            if name.contains("-part") {
                continue;
            }
            if let Ok(target) = fs::canonicalize(&p) {
                let target_str = target.to_string_lossy().to_string();
                map.entry(target_str)
                    .or_default()
                    .push(p.to_string_lossy().to_string());
            }
        }
    }
    for links in map.values_mut() {
        links.sort();
    }
    map
}

pub fn is_virtual_non_target_disk(name: &str) -> bool {
    name.starts_with("zram")
        || name.starts_with("loop")
        || name.starts_with("ram")
        || name.starts_with("sr")
        || name.starts_with("fd")
}

pub fn detect_block_devices() -> Result<Vec<BlockDevice>> {
    let out = Command::new("lsblk")
        .args([
            "-J",
            "-b",
            "-d",
            "-o",
            "NAME,PATH,SIZE,MODEL,VENDOR,SERIAL,TRAN,ROTA,RM,TYPE",
        ])
        .output()?;
    if !out.status.success() {
        bail!(
            "lsblk failed: {}",
            String::from_utf8_lossy(&out.stderr)
        );
    }
    let parsed: LsblkOutput = serde_json::from_slice(&out.stdout)?;
    let by_id_map = collect_by_id_map();

    let mut devices = Vec::new();
    for d in parsed.blockdevices {
        if d.dev_type != "disk" || is_virtual_non_target_disk(&d.name) {
            continue;
        }
        let canon = fs::canonicalize(&d.path)
            .map(|p| p.to_string_lossy().to_string())
            .unwrap_or_else(|_| d.path.clone());
        let by_id_links = by_id_map.get(&canon).cloned().unwrap_or_default();

        devices.push(BlockDevice {
            name: d.name,
            path: d.path,
            size_bytes: d.size,
            model: d.model.unwrap_or_default().trim().to_string(),
            vendor: d.vendor.unwrap_or_default().trim().to_string(),
            serial: d.serial.unwrap_or_default().trim().to_string(),
            transport: d.tran.unwrap_or_default().trim().to_lowercase(),
            rotational: d.rota.unwrap_or(false),
            removable: d.rm.unwrap_or(false),
            by_id_links,
        });
    }
    Ok(devices)
}

#[derive(Debug, Default)]
pub struct DiskCriteria {
    pub exact_path: Option<String>,
    pub size_bytes: Option<u64>,
    pub transport: Option<String>,
    pub rotational: Option<bool>,
    pub allow_removable: bool,
    pub substrings: Vec<String>,
}

fn parse_size_token(tok: &str) -> Option<u64> {
    let lower = tok.to_lowercase();
    let (num_str, mult) = if let Some(s) = lower.strip_suffix("tb") {
        (s, 1_000_000_000_000.0)
    } else if let Some(s) = lower.strip_suffix('t') {
        (s, 1_000_000_000_000.0)
    } else if let Some(s) = lower.strip_suffix("gb") {
        (s, 1_000_000_000.0)
    } else if let Some(s) = lower.strip_suffix('g') {
        (s, 1_000_000_000.0)
    } else if let Some(s) = lower.strip_suffix("mb") {
        (s, 1_000_000.0)
    } else if let Some(s) = lower.strip_suffix('m') {
        (s, 1_000_000.0)
    } else {
        return None;
    };
    let n: f64 = num_str.parse().ok()?;
    Some((n * mult) as u64)
}

pub fn parse_descriptor(desc: &str) -> DiskCriteria {
    let mut criteria = DiskCriteria::default();
    let trimmed = desc.trim();
    if trimmed.is_empty() || trimmed.eq_ignore_ascii_case("disk") {
        return criteria;
    }

    for token in trimmed.split_whitespace() {
        let lower = token.to_lowercase();
        if token.starts_with("/dev/") {
            criteria.exact_path = Some(token.to_string());
            criteria.allow_removable = true;
        } else if lower == "nvme" {
            criteria.transport = Some("nvme".to_string());
            criteria.rotational = Some(false);
        } else if matches!(lower.as_str(), "sata" | "sas" | "usb" | "virtio") {
            if lower == "usb" {
                criteria.allow_removable = true;
            }
            criteria.transport = Some(lower);
        } else if lower == "ssd" {
            criteria.rotational = Some(false);
        } else if lower == "hdd" || lower == "spinning" {
            criteria.rotational = Some(true);
        } else if lower == "disk" {
            continue;
        } else if let Some(sz) = parse_size_token(token) {
            criteria.size_bytes = Some(sz);
        } else {
            criteria.substrings.push(lower);
        }
    }

    criteria
}

pub fn matches_device(criteria: &DiskCriteria, dev: &BlockDevice) -> bool {
    if let Some(ep) = &criteria.exact_path {
        if dev.path != *ep && !dev.by_id_links.iter().any(|l| l == ep) {
            return false;
        }
    }
    if !criteria.allow_removable && dev.removable {
        return false;
    }
    if let Some(t) = &criteria.transport {
        if dev.transport != *t && !(t == "virtio" && dev.name.starts_with("vd")) {
            return false;
        }
    }
    if let Some(rot) = criteria.rotational {
        if dev.rotational != rot {
            return false;
        }
    }
    if let Some(target_sz) = criteria.size_bytes {
        let low = (target_sz as f64 * 0.85) as u64;
        let high = (target_sz as f64 * 1.15) as u64;
        if dev.size_bytes < low || dev.size_bytes > high {
            return false;
        }
    }
    let haystack = format!(
        "{} {} {} {} {}",
        dev.vendor,
        dev.model,
        dev.serial,
        dev.path,
        dev.by_id_links.join(" ")
    )
    .to_lowercase();
    for sub in &criteria.substrings {
        if !haystack.contains(sub) {
            return false;
        }
    }
    true
}

pub fn resolve_disk_roles(
    roles: &[DiskRoleSpec],
    candidates: &[BlockDevice],
    overrides: &HashMap<String, String>,
) -> Result<HashMap<String, String>> {
    let mut resolved = HashMap::new();
    let mut claimed: HashSet<String> = HashSet::new();

    for role in roles {
        let desc = overrides
            .get(&role.name)
            .map(String::as_str)
            .unwrap_or(role.descriptor.as_str());
        let criteria = parse_descriptor(desc);
        let matched: Vec<&BlockDevice> = candidates
            .iter()
            .filter(|d| matches_device(&criteria, d))
            .collect();

        if matched.is_empty() {
            bail!(
                "Disk role '{}' (descriptor {:?}) matched 0 block devices.",
                role.name,
                desc
            );
        }

        let unclaimed: Vec<&BlockDevice> = matched
            .iter()
            .copied()
            .filter(|d| !claimed.contains(&d.path))
            .collect();

        if unclaimed.is_empty() {
            bail!(
                "Disk role '{}' (descriptor {:?}) only matched already-claimed disks.",
                role.name,
                desc
            );
        }
        if unclaimed.len() > 1 {
            let list: Vec<String> = unclaimed
                .iter()
                .map(|d| format!("{} ({}, {}B)", d.path, d.model, d.size_bytes))
                .collect();
            bail!(
                "Disk role '{}' (descriptor {:?}) is ambiguous, matched {} devices: {}",
                role.name,
                desc,
                unclaimed.len(),
                list.join(", ")
            );
        }

        let chosen = unclaimed[0];
        claimed.insert(chosen.path.clone());
        resolved.insert(role.name.clone(), chosen.preferred_path());
    }

    Ok(resolved)
}
