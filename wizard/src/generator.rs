use crate::catalog::{system_for_platform_id, Blueprint};
use crate::hardware::MatchedHardware;
use anyhow::Result;
use std::collections::HashMap;
use std::fs;
use std::path::Path;

#[derive(Debug, Clone)]
pub struct GenerateConfig {
    pub hostname: String,
    pub username: String,
    pub password: String,
    pub ssh_keys: Vec<String>,
    pub ournix_flake_url: String,
    pub blueprint: Blueprint,
    pub disk_devices: HashMap<String, String>,
    pub hardware: Option<MatchedHardware>,
}

fn nix_str(s: &str) -> String {
    serde_json::to_string(s).unwrap_or_else(|_| "\"\"".to_string())
}

fn nix_str_list(items: &[String]) -> String {
    if items.is_empty() {
        return "[ ]".to_string();
    }
    let parts: Vec<String> = items.iter().map(|s| nix_str(s)).collect();
    format!("[ {} ]", parts.join(" "))
}

pub fn render_flake_nix(cfg: &GenerateConfig) -> String {
    let bp = &cfg.blueprint;

    let machine_expr = match &bp.machine {
        Some(m) => nix_str(m),
        None => "null".to_string(),
    };

    let art_expr = match &bp.art {
        Some(a) => nix_str(a),
        None => "null".to_string(),
    };

    let wm_expr = match &bp.wm {
        Some(w) => nix_str(w),
        None => "null".to_string(),
    };

    let shell_expr = match &bp.shell {
        Some(s) => nix_str(s),
        None => "null".to_string(),
    };

    let theme_expr = match &bp.theme {
        Some(t) if bp.tier1_theme.is_none() => nix_str(t),
        _ => "null".to_string(),
    };

    let tier1_expr = if bp.tier1_art.is_some() {
        "builtins.fromJSON (builtins.readFile ./tier1-art.json)".to_string()
    } else {
        "null".to_string()
    };

    let tier1_theme_expr = if bp.tier1_theme.is_some() {
        "builtins.fromJSON (builtins.readFile ./tier1-theme.json)".to_string()
    } else {
        "null".to_string()
    };

    let mut disk_lines = Vec::new();
    let mut keys: Vec<&String> = cfg.disk_devices.keys().collect();
    keys.sort();
    for k in keys {
        disk_lines.push(format!("          {} = {};", k, nix_str(&cfg.disk_devices[k])));
    }
    let disk_attr = if disk_lines.is_empty() {
        "{ }".to_string()
    } else {
        format!("{{\n{}\n        }}", disk_lines.join("\n"))
    };

    let system = system_for_platform_id(&bp.platform);

    format!(
        r#"{{
  description = "Ournix system configuration for {hostname}";

  inputs.ournix.url = {flake_url};

  outputs = {{ ournix, ... }}: {{
    nixosConfigurations.{hostname} = ournix.lib.mkSystem {{
      system = {system};
      hostname = {hostname_str};
      platform = {platform};
      machine = {machine};
      quirks = {quirks};
      compute = {compute};
      profile = {profile};
      art = {art};
      tier1Art = {tier1};
      wm = {wm};
      shell = {shell};
      theme = {theme};
      tier1Theme = {tier1_theme};
      modules = {modules};
      diskLayout = {disk_layout};
      diskDevices = {disk_devices};
      users.{username} = {{
        initialPassword = {password};
        sshKeys = {ssh_keys};
      }};
    }};
  }};
}}
"#,
        hostname = cfg.hostname,
        system = nix_str(system),
        hostname_str = nix_str(&cfg.hostname),
        flake_url = nix_str(&cfg.ournix_flake_url),
        platform = nix_str(&bp.platform),
        machine = machine_expr,
        quirks = nix_str_list(&bp.quirks),
        compute = nix_str_list(&bp.compute),
        profile = nix_str(&bp.profile),
        art = art_expr,
        tier1 = tier1_expr,
        wm = wm_expr,
        shell = shell_expr,
        theme = theme_expr,
        tier1_theme = tier1_theme_expr,
        modules = nix_str_list(&bp.modules),
        disk_layout = nix_str(&bp.disk_layout),
        disk_devices = disk_attr,
        username = cfg.username,
        password = nix_str(&cfg.password),
        ssh_keys = nix_str_list(&cfg.ssh_keys),
    )
}

pub fn write_generated_config(output_dir: &Path, cfg: &GenerateConfig) -> Result<()> {
    fs::create_dir_all(output_dir)?;

    let flake_nix = render_flake_nix(cfg);
    fs::write(output_dir.join("flake.nix"), flake_nix)?;

    let bp_json = serde_json::to_string_pretty(&cfg.blueprint)?;
    fs::write(output_dir.join("blueprint.json"), format!("{}\n", bp_json))?;

    if let Some(tier1) = &cfg.blueprint.tier1_art {
        let t1_json = serde_json::to_string_pretty(tier1)?;
        fs::write(output_dir.join("tier1-art.json"), format!("{}\n", t1_json))?;
    }

    if let Some(tier1_theme) = &cfg.blueprint.tier1_theme {
        let t1_json = serde_json::to_string_pretty(tier1_theme)?;
        fs::write(output_dir.join("tier1-theme.json"), format!("{}\n", t1_json))?;
    }

    if let Some(hw) = &cfg.hardware {
        let hw_json = serde_json::to_string_pretty(hw)?;
        fs::write(output_dir.join("hardware.json"), format!("{}\n", hw_json))?;
    }

    Ok(())
}
