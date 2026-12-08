use anyhow::{bail, Result};
use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};
use std::path::Path;

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "kebab-case")]
pub enum CachePolicy {
    NixosCache,
    HomelabCache,
    LocalBuild,
}

impl CachePolicy {
    pub fn as_str(&self) -> &'static str {
        match self {
            CachePolicy::NixosCache => "nixos-cache",
            CachePolicy::HomelabCache => "homelab-cache",
            CachePolicy::LocalBuild => "local-build",
        }
    }

    pub fn severity(&self) -> u8 {
        match self {
            CachePolicy::NixosCache => 0,
            CachePolicy::HomelabCache => 1,
            CachePolicy::LocalBuild => 2,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct QuirkMatch {
    #[serde(default)]
    pub pci_ids: Vec<String>,
    #[serde(default)]
    pub pci_vendor: Option<String>,
    #[serde(default)]
    pub usb_ids: Vec<String>,
    #[serde(default)]
    pub cpu_model_regex: Option<String>,
    #[serde(default)]
    pub chassis_types: Vec<u32>,
    #[serde(default)]
    pub dmi_vendor: Option<String>,
    #[serde(default)]
    pub device_tree_prefix: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct QuirkUnit {
    pub id: String,
    pub name: String,
    pub description: String,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(default)]
    pub platforms: Vec<String>,
    #[serde(default)]
    pub requires: Vec<String>,
    #[serde(default)]
    pub conflicts: Vec<String>,
    pub cache_policy: CachePolicy,
    pub safety: String,
    #[serde(default)]
    pub rationale: String,
    #[serde(rename = "match")]
    pub match_rules: QuirkMatch,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct DmiMatch {
    #[serde(default)]
    pub sys_vendor: Option<String>,
    #[serde(default)]
    pub product_name_pattern: Option<String>,
    #[serde(default)]
    pub board_name_pattern: Option<String>,
    #[serde(default)]
    pub chassis_types: Vec<u32>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MachineMatch {
    pub dmi: DmiMatch,
    #[serde(default)]
    pub device_tree_prefix: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DiskRoleSpec {
    pub name: String,
    pub descriptor: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MachineUnit {
    pub id: String,
    pub name: String,
    pub description: String,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(default)]
    pub platforms: Vec<String>,
    #[serde(default)]
    pub requires: Vec<String>,
    #[serde(default)]
    pub conflicts: Vec<String>,
    pub cache_policy: CachePolicy,
    #[serde(default)]
    pub is_generic: bool,
    #[serde(rename = "match")]
    pub match_rules: MachineMatch,
    #[serde(default)]
    pub quirks: Vec<String>,
    #[serde(default)]
    pub recommended_compute: Vec<String>,
    #[serde(default)]
    pub default_disk_roles: Vec<DiskRoleSpec>,
}

fn default_platform_family() -> String {
    "amd64".to_string()
}

fn default_platform_arch() -> String {
    "x86_64".to_string()
}

fn default_platform_system() -> String {
    "x86_64-linux".to_string()
}

fn default_true() -> bool {
    true
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct PlatformUnit {
    pub id: String,
    pub name: String,
    pub description: String,
    #[serde(default = "default_platform_family")]
    pub family: String,
    #[serde(default = "default_platform_arch")]
    pub arch: String,
    #[serde(default = "default_platform_system")]
    pub system: String,
    #[serde(default)]
    pub platforms: Vec<String>,
    #[serde(default = "default_true")]
    pub allow_auto_install: bool,
    #[serde(default)]
    pub console: String,
    pub cache_policy: CachePolicy,
    pub bootloader: String,
    #[serde(default)]
    pub requires: Vec<String>,
    #[serde(default)]
    pub conflicts: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ComputeMatch {
    #[serde(default)]
    pub pci_vendor: Option<String>,
    #[serde(default)]
    pub device_tree_prefix: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ComputeUnit {
    pub id: String,
    pub name: String,
    pub description: String,
    #[serde(default)]
    pub platforms: Vec<String>,
    pub cache_policy: CachePolicy,
    pub vendor: String,
    pub api: String,
    #[serde(default)]
    pub requires: Vec<String>,
    #[serde(default)]
    pub conflicts: Vec<String>,
    #[serde(rename = "match")]
    pub match_rules: ComputeMatch,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ModuleUnit {
    pub id: String,
    pub name: String,
    pub description: String,
    pub category: String,
    #[serde(default)]
    pub platforms: Vec<String>,
    pub cache_policy: CachePolicy,
    #[serde(default)]
    pub requires: Vec<String>,
    #[serde(default)]
    pub conflicts: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SshPosture {
    pub enable: bool,
    pub open_firewall: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ProfileUnit {
    pub id: String,
    pub name: String,
    pub description: String,
    #[serde(default)]
    pub platforms: Vec<String>,
    pub cache_policy: CachePolicy,
    #[serde(default)]
    pub modules: Vec<String>,
    #[serde(default)]
    pub default_art: Option<String>,
    #[serde(default)]
    pub requires: Vec<String>,
    #[serde(default)]
    pub conflicts: Vec<String>,
    pub ssh: SshPosture,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ArtPreview {
    #[serde(default)]
    pub summary: String,
    #[serde(default)]
    pub palette: Vec<String>,
    #[serde(default)]
    pub fonts: Vec<String>,
    #[serde(default)]
    pub apps: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ArtUnit {
    pub id: String,
    pub name: String,
    pub description: String,
    pub author: String,
    #[serde(default)]
    pub platforms: Vec<String>,
    pub cache_policy: CachePolicy,
    pub desktop: String,
    pub preview: ArtPreview,
    #[serde(default)]
    pub requires: Vec<String>,
    #[serde(default)]
    pub conflicts: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct DiskLayoutUnit {
    pub id: String,
    pub name: String,
    pub description: String,
    #[serde(default)]
    pub platforms: Vec<String>,
    pub cache_policy: CachePolicy,
    pub mode: String,
    #[serde(default)]
    pub bootloaders: Vec<String>,
    #[serde(default)]
    pub roles: Vec<DiskRoleSpec>,
    #[serde(default)]
    pub requires: Vec<String>,
    #[serde(default)]
    pub conflicts: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Catalog {
    pub version: u32,
    pub name: String,
    pub quirks: Vec<QuirkUnit>,
    pub machines: Vec<MachineUnit>,
    pub platforms: Vec<PlatformUnit>,
    pub compute: Vec<ComputeUnit>,
    pub modules: Vec<ModuleUnit>,
    pub profiles: Vec<ProfileUnit>,
    pub art: Vec<ArtUnit>,
    pub disk_layouts: Vec<DiskLayoutUnit>,
}

#[derive(Debug, Clone, Serialize, Deserialize, Default)]
#[serde(rename_all = "camelCase")]
pub struct Tier1ArtSpec {
    pub id: String,
    pub name: String,
    #[serde(default)]
    pub description: String,
    #[serde(default)]
    pub author: String,
    pub desktop: String,
    #[serde(default)]
    pub color_scheme: Option<String>,
    #[serde(default)]
    pub theme: Option<String>,
    #[serde(default)]
    pub icon_theme: Option<String>,
    #[serde(default)]
    pub font_mono: Option<String>,
    #[serde(default)]
    pub font_ui: Option<String>,
    #[serde(default)]
    pub konsole_color_scheme: Option<String>,
    #[serde(default)]
    pub shell: Option<String>,
    #[serde(default)]
    pub palette: Vec<String>,
    #[serde(default)]
    pub apps: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Blueprint {
    #[serde(default)]
    pub short_code: Option<String>,
    #[serde(default)]
    pub name: String,
    #[serde(default)]
    pub description: String,
    #[serde(default = "default_platform")]
    pub platform: String,
    #[serde(default)]
    pub machine: Option<String>,
    #[serde(default)]
    pub quirks: Vec<String>,
    #[serde(default)]
    pub compute: Vec<String>,
    #[serde(default = "default_profile")]
    pub profile: String,
    #[serde(default)]
    pub art: Option<String>,
    #[serde(default)]
    pub tier1_art: Option<Tier1ArtSpec>,
    #[serde(default)]
    pub modules: Vec<String>,
    #[serde(default = "default_disk_layout")]
    pub disk_layout: String,
}

fn default_platform() -> String {
    "x86_64-systemd-boot".to_string()
}

fn default_profile() -> String {
    "headless-server".to_string()
}

fn default_disk_layout() -> String {
    "single-disk-ext4".to_string()
}

impl Default for Blueprint {
    fn default() -> Self {
        Self {
            short_code: None,
            name: "Custom Ournix System".to_string(),
            description: String::new(),
            platform: default_platform(),
            machine: None,
            quirks: Vec::new(),
            compute: Vec::new(),
            profile: default_profile(),
            art: None,
            tier1_art: None,
            modules: Vec::new(),
            disk_layout: default_disk_layout(),
        }
    }
}

#[derive(Debug, Clone)]
pub struct ValidationSummary {
    pub errors: Vec<String>,
    pub effective_modules: Vec<String>,
    pub effective_quirks: Vec<String>,
    pub cache_policy: CachePolicy,
    pub system: String,
    pub platform_family: String,
    pub allow_auto_install: bool,
}

pub fn system_for_platform_id(platform_id: &str) -> &'static str {
    if platform_id.starts_with("aarch64") || platform_id == "apple-silicon" {
        "aarch64-linux"
    } else {
        "x86_64-linux"
    }
}

pub fn supports_system(unit_platforms: &[String], target_system: &str) -> bool {
    unit_platforms.is_empty() || unit_platforms.iter().any(|p| p == target_system)
}

impl Catalog {
    pub fn load_from_path(path: &Path) -> Result<Self> {
        let raw = std::fs::read_to_string(path)?;
        let catalog: Catalog = serde_json::from_str(&raw)?;
        Ok(catalog)
    }

    pub fn load_default() -> Result<Self> {
        let candidates = [
            Path::new("/etc/ournix/catalog.json").to_path_buf(),
            Path::new("catalog.json").to_path_buf(),
        ];
        for p in &candidates {
            if p.is_file() {
                return Self::load_from_path(p);
            }
        }
        bail!("catalog.json not found at /etc/ournix/catalog.json or ./catalog.json")
    }

    pub fn find_platform(&self, id: &str) -> Option<&PlatformUnit> {
        self.platforms.iter().find(|p| p.id == id)
    }

    pub fn platform_system(&self, id: &str) -> String {
        self.find_platform(id)
            .map(|p| p.system.clone())
            .unwrap_or_else(|| system_for_platform_id(id).to_string())
    }

    pub fn find_disk_layout(&self, id: &str) -> Option<&DiskLayoutUnit> {
        self.disk_layouts.iter().find(|d| d.id == id)
    }

    pub fn find_machine(&self, id: &str) -> Option<&MachineUnit> {
        self.machines.iter().find(|m| m.id == id)
    }

    pub fn find_profile(&self, id: &str) -> Option<&ProfileUnit> {
        self.profiles.iter().find(|p| p.id == id)
    }

    pub fn validate_blueprint(&self, bp: &Blueprint) -> ValidationSummary {
        let mut errors = Vec::new();
        let mut selected_ids: HashSet<String> = HashSet::new();
        let mut reqs_by_id: HashMap<String, Vec<String>> = HashMap::new();
        let mut confs_by_id: HashMap<String, Vec<String>> = HashMap::new();
        let mut unit_platforms: Vec<(String, Vec<String>)> = Vec::new();
        let mut max_cache = CachePolicy::NixosCache;
        let mut resolved_system = system_for_platform_id(&bp.platform).to_string();
        let mut platform_family = if resolved_system == "aarch64-linux" {
            if bp.platform == "apple-silicon" {
                "apple-silicon".to_string()
            } else {
                "aarch64".to_string()
            }
        } else {
            "amd64".to_string()
        };
        let mut allow_auto_install = true;

        let mut bump_cache = |cp: &CachePolicy| {
            if cp.severity() > max_cache.severity() {
                max_cache = cp.clone();
            }
        };

        if let Some(p) = self.platforms.iter().find(|p| p.id == bp.platform) {
            selected_ids.insert(p.id.clone());
            reqs_by_id.insert(p.id.clone(), p.requires.clone());
            confs_by_id.insert(p.id.clone(), p.conflicts.clone());
            resolved_system = p.system.clone();
            platform_family = p.family.clone();
            allow_auto_install = p.allow_auto_install;
            bump_cache(&p.cache_policy);
        } else {
            errors.push(format!("Unknown platform '{}'", bp.platform));
        }

        let mut machine_quirks = Vec::new();
        if let Some(mid) = &bp.machine {
            if let Some(m) = self.machines.iter().find(|m| m.id == *mid) {
                selected_ids.insert(m.id.clone());
                reqs_by_id.insert(m.id.clone(), m.requires.clone());
                confs_by_id.insert(m.id.clone(), m.conflicts.clone());
                unit_platforms.push((m.id.clone(), m.platforms.clone()));
                machine_quirks = m.quirks.clone();
                bump_cache(&m.cache_policy);
            } else {
                errors.push(format!("Unknown machine '{}'", mid));
            }
        }

        let mut effective_quirks = Vec::new();
        for qid in machine_quirks.iter().chain(bp.quirks.iter()) {
            if !effective_quirks.contains(qid) {
                effective_quirks.push(qid.clone());
            }
        }
        for qid in &effective_quirks {
            if let Some(q) = self.quirks.iter().find(|q| q.id == *qid) {
                selected_ids.insert(q.id.clone());
                reqs_by_id.insert(q.id.clone(), q.requires.clone());
                confs_by_id.insert(q.id.clone(), q.conflicts.clone());
                unit_platforms.push((q.id.clone(), q.platforms.clone()));
                bump_cache(&q.cache_policy);
            } else {
                errors.push(format!("Unknown quirk '{}'", qid));
            }
        }

        for cid in &bp.compute {
            if let Some(c) = self.compute.iter().find(|c| c.id == *cid) {
                selected_ids.insert(c.id.clone());
                reqs_by_id.insert(c.id.clone(), c.requires.clone());
                confs_by_id.insert(c.id.clone(), c.conflicts.clone());
                unit_platforms.push((c.id.clone(), c.platforms.clone()));
                bump_cache(&c.cache_policy);
            } else {
                errors.push(format!("Unknown compute stack '{}'", cid));
            }
        }

        let mut profile_mods = vec!["core".to_string()];
        let mut default_art = None;
        if let Some(pr) = self.profiles.iter().find(|p| p.id == bp.profile) {
            selected_ids.insert(pr.id.clone());
            reqs_by_id.insert(pr.id.clone(), pr.requires.clone());
            confs_by_id.insert(pr.id.clone(), pr.conflicts.clone());
            unit_platforms.push((pr.id.clone(), pr.platforms.clone()));
            profile_mods.extend(pr.modules.clone());
            default_art = pr.default_art.clone();
            bump_cache(&pr.cache_policy);
        } else {
            errors.push(format!("Unknown profile '{}'", bp.profile));
        }

        let mut effective_modules = Vec::new();
        for mid in profile_mods.iter().chain(bp.modules.iter()) {
            if !effective_modules.contains(mid) {
                effective_modules.push(mid.clone());
            }
        }
        for mid in &effective_modules {
            if let Some(m) = self.modules.iter().find(|m| m.id == *mid) {
                selected_ids.insert(m.id.clone());
                reqs_by_id.insert(m.id.clone(), m.requires.clone());
                confs_by_id.insert(m.id.clone(), m.conflicts.clone());
                unit_platforms.push((m.id.clone(), m.platforms.clone()));
                bump_cache(&m.cache_policy);
            } else {
                errors.push(format!("Unknown module '{}'", mid));
            }
        }

        if bp.tier1_art.is_none() {
            let art_id = bp.art.clone().or(default_art);
            if let Some(aid) = art_id {
                if let Some(a) = self.art.iter().find(|a| a.id == aid) {
                    selected_ids.insert(a.id.clone());
                    reqs_by_id.insert(a.id.clone(), a.requires.clone());
                    confs_by_id.insert(a.id.clone(), a.conflicts.clone());
                    unit_platforms.push((a.id.clone(), a.platforms.clone()));
                    bump_cache(&a.cache_policy);
                } else {
                    errors.push(format!("Unknown art pack '{}'", aid));
                }
            }
        }

        if let Some(dl) = self.disk_layouts.iter().find(|d| d.id == bp.disk_layout) {
            selected_ids.insert(dl.id.clone());
            reqs_by_id.insert(dl.id.clone(), dl.requires.clone());
            confs_by_id.insert(dl.id.clone(), dl.conflicts.clone());
            unit_platforms.push((dl.id.clone(), dl.platforms.clone()));
            bump_cache(&dl.cache_policy);
        } else {
            errors.push(format!("Unknown disk layout '{}'", bp.disk_layout));
        }

        for (id, reqs) in &reqs_by_id {
            for r in reqs {
                if !selected_ids.contains(r) {
                    errors.push(format!("'{}' requires '{}'", id, r));
                }
            }
        }
        for (id, confs) in &confs_by_id {
            for c in confs {
                if selected_ids.contains(c) {
                    errors.push(format!("'{}' conflicts with '{}'", id, c));
                }
            }
        }
        for (id, plats) in &unit_platforms {
            if !supports_system(plats, &resolved_system) {
                errors.push(format!(
                    "'{}' does not support platform system '{}' (supported: {})",
                    id,
                    resolved_system,
                    plats.join(", ")
                ));
            }
        }

        ValidationSummary {
            errors,
            effective_modules,
            effective_quirks,
            cache_policy: max_cache,
            system: resolved_system,
            platform_family,
            allow_auto_install,
        }
    }
}
