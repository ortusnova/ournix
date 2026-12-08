use crate::catalog::{Catalog, MachineUnit, QuirkUnit};
use regex::Regex;
use serde::{Deserialize, Serialize};
use std::collections::HashSet;
use std::fs;
use std::path::Path;

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub struct PciDevice {
    pub slot: String,
    pub vendor: String,
    pub device: String,
    pub class_hex: String,
}

impl PciDevice {
    pub fn id(&self) -> String {
        format!("{}:{}", self.vendor.to_lowercase(), self.device.to_lowercase())
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub struct DmiInfo {
    pub sys_vendor: String,
    pub product_name: String,
    pub board_name: String,
    pub chassis_type: u32,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub struct HardwareFacts {
    pub pci_devices: Vec<PciDevice>,
    pub usb_ids: Vec<String>,
    pub dmi: DmiInfo,
    pub cpu_model: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MatchedHardware {
    pub facts: HardwareFacts,
    pub machine: Option<String>,
    pub auto_quirks: Vec<String>,
    pub opt_in_quirks: Vec<String>,
    pub suggested_compute: Vec<String>,
}

fn read_trimmed(path: &Path) -> String {
    fs::read_to_string(path)
        .map(|s| s.trim().to_string())
        .unwrap_or_default()
}

fn strip_0x(s: &str) -> String {
    s.trim().trim_start_matches("0x").to_lowercase()
}

pub fn scan_live_hardware() -> HardwareFacts {
    let mut pci_devices = Vec::new();
    if let Ok(entries) = fs::read_dir("/sys/bus/pci/devices") {
        for entry in entries.flatten() {
            let p = entry.path();
            let vendor = strip_0x(&read_trimmed(&p.join("vendor")));
            let device = strip_0x(&read_trimmed(&p.join("device")));
            let class_hex = strip_0x(&read_trimmed(&p.join("class")));
            if !vendor.is_empty() && !device.is_empty() {
                pci_devices.push(PciDevice {
                    slot: entry.file_name().to_string_lossy().to_string(),
                    vendor,
                    device,
                    class_hex,
                });
            }
        }
    }
    pci_devices.sort_by(|a, b| a.slot.cmp(&b.slot));

    let mut usb_set = HashSet::new();
    if let Ok(entries) = fs::read_dir("/sys/bus/usb/devices") {
        for entry in entries.flatten() {
            let p = entry.path();
            let vid = read_trimmed(&p.join("idVendor")).to_lowercase();
            let pid = read_trimmed(&p.join("idProduct")).to_lowercase();
            if !vid.is_empty() && !pid.is_empty() {
                usb_set.insert(format!("{}:{}", vid, pid));
            }
        }
    }
    let mut usb_ids: Vec<String> = usb_set.into_iter().collect();
    usb_ids.sort();

    let dmi_dir = Path::new("/sys/class/dmi/id");
    let chassis_type = read_trimmed(&dmi_dir.join("chassis_type"))
        .parse::<u32>()
        .unwrap_or(0);
    let dmi = DmiInfo {
        sys_vendor: read_trimmed(&dmi_dir.join("sys_vendor")),
        product_name: read_trimmed(&dmi_dir.join("product_name")),
        board_name: read_trimmed(&dmi_dir.join("board_name")),
        chassis_type,
    };

    let cpu_model = fs::read_to_string("/proc/cpuinfo")
        .ok()
        .and_then(|txt| {
            txt.lines()
                .find(|l| l.starts_with("model name"))
                .and_then(|l| l.split_once(':'))
                .map(|(_, rhs)| rhs.trim().to_string())
        })
        .unwrap_or_default();

    HardwareFacts {
        pci_devices,
        usb_ids,
        dmi,
        cpu_model,
    }
}

pub fn glob_match(pattern: &str, value: &str) -> bool {
    let mut regex_str = String::from("^");
    for ch in pattern.chars() {
        match ch {
            '*' => regex_str.push_str(".*"),
            '?' => regex_str.push('.'),
            c => regex_str.push_str(&regex::escape(&c.to_string())),
        }
    }
    regex_str.push('$');
    Regex::new(&regex_str)
        .map(|re| re.is_match(value))
        .unwrap_or(false)
}

pub fn quirk_matches(q: &QuirkUnit, facts: &HardwareFacts) -> bool {
    let m = &q.match_rules;
    let pci_ids: HashSet<String> = facts.pci_devices.iter().map(|d| d.id()).collect();
    let usb_ids: HashSet<String> = facts.usb_ids.iter().map(|u| u.to_lowercase()).collect();

    let mut checks = Vec::new();

    if !m.pci_ids.is_empty() {
        checks.push(m.pci_ids.iter().any(|id| pci_ids.contains(&id.to_lowercase())));
    }
    if let Some(vendor) = &m.pci_vendor {
        let v = vendor.to_lowercase();
        checks.push(facts.pci_devices.iter().any(|d| d.vendor.to_lowercase() == v));
    }
    if !m.usb_ids.is_empty() {
        checks.push(m.usb_ids.iter().any(|id| usb_ids.contains(&id.to_lowercase())));
    }
    if let Some(cpu_re) = &m.cpu_model_regex {
        let matched = Regex::new(cpu_re)
            .map(|re| re.is_match(&facts.cpu_model))
            .unwrap_or(false);
        checks.push(matched);
    }
    if !m.chassis_types.is_empty() {
        checks.push(m.chassis_types.contains(&facts.dmi.chassis_type));
    }

    !checks.is_empty() && checks.into_iter().all(|c| c)
}

pub fn machine_matches(machine: &MachineUnit, dmi: &DmiInfo) -> bool {
    let dm = &machine.match_rules.dmi;
    let mut has_criterion = false;

    if let Some(v) = &dm.sys_vendor {
        has_criterion = true;
        if dmi.sys_vendor != *v {
            return false;
        }
    }

    if let Some(pat) = &dm.product_name_pattern {
        has_criterion = true;
        if !glob_match(pat, &dmi.product_name) {
            if let Some(bpat) = &dm.board_name_pattern {
                if !glob_match(bpat, &dmi.board_name) {
                    return false;
                }
            } else {
                return false;
            }
        }
    } else if let Some(bpat) = &dm.board_name_pattern {
        has_criterion = true;
        if !glob_match(bpat, &dmi.board_name) {
            return false;
        }
    }

    if !dm.chassis_types.is_empty() {
        has_criterion = true;
        if !dm.chassis_types.contains(&dmi.chassis_type) {
            return false;
        }
    }

    has_criterion
}

pub fn match_hardware(catalog: &Catalog, facts: &HardwareFacts) -> MatchedHardware {
    let mut specific: Option<&MachineUnit> = None;
    let mut generic: Option<&MachineUnit> = None;

    for m in &catalog.machines {
        if machine_matches(m, &facts.dmi) {
            if m.is_generic {
                if generic.is_none() {
                    generic = Some(m);
                }
            } else if specific.is_none() {
                specific = Some(m);
            }
        }
    }
    let chosen_machine = specific.or(generic);

    let mut auto_quirks = Vec::new();
    let mut opt_in_quirks = Vec::new();
    for q in &catalog.quirks {
        if quirk_matches(q, facts) {
            if q.safety == "auto" {
                auto_quirks.push(q.id.clone());
            } else {
                opt_in_quirks.push(q.id.clone());
            }
        }
    }

    let vendors: HashSet<String> = facts
        .pci_devices
        .iter()
        .filter(|d| d.class_hex.starts_with("03")) // Display/VGA/3D controllers
        .map(|d| d.vendor.to_lowercase())
        .collect();

    let mut suggested_compute = Vec::new();
    if let Some(m) = chosen_machine {
        for c in &m.recommended_compute {
            if !suggested_compute.contains(c) {
                suggested_compute.push(c.clone());
            }
        }
    }
    if suggested_compute.is_empty() {
        for c in &catalog.compute {
            if c.api == "vulkan" {
                if let Some(pv) = &c.match_rules.pci_vendor {
                    if vendors.contains(&pv.to_lowercase()) && !suggested_compute.contains(&c.id) {
                        suggested_compute.push(c.id.clone());
                    }
                }
            }
        }
    }

    MatchedHardware {
        facts: facts.clone(),
        machine: chosen_machine.map(|m| m.id.clone()),
        auto_quirks,
        opt_in_quirks,
        suggested_compute,
    }
}

pub fn diff_quirks(
    catalog: &Catalog,
    facts: &HardwareFacts,
    manifest_quirks: &[String],
) -> (Vec<String>, Vec<String>) {
    let matched = match_hardware(catalog, facts);
    let desired: HashSet<String> = matched
        .auto_quirks
        .into_iter()
        .collect();
    let current: HashSet<String> = manifest_quirks.iter().cloned().collect();

    let mut to_add: Vec<String> = desired.difference(&current).cloned().collect();
    let mut to_remove: Vec<String> = current.difference(&desired).cloned().collect();
    to_add.sort();
    to_remove.sort();
    (to_add, to_remove)
}
