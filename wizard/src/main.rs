use anyhow::{bail, Result};
use clap::{Parser, Subcommand};
use ournix::api::{fetch_blueprint, submit_hardware_facts};
use ournix::catalog::{Blueprint, Catalog};
use ournix::disk::{detect_block_devices, resolve_disk_roles};
use ournix::generator::{write_generated_config, GenerateConfig};
use ournix::hardware::{diff_quirks, match_hardware, scan_live_hardware};
use ournix::installer::{run_install, InstallOptions};
use ournix::tui::run_tui;
use serde::Deserialize;
use std::collections::HashMap;
use std::fs;
use std::path::PathBuf;

#[derive(Parser)]
#[command(name = "ournix", version, about = "Ournix modular NixOS wizard & hardware scanner")]
struct Cli {
    #[arg(long, global = true)]
    catalog: Option<PathBuf>,

    #[command(subcommand)]
    command: Option<Commands>,
}

#[derive(Subcommand)]
enum Commands {
    /// Launch the interactive ratatui installation wizard
    Wizard {
        #[arg(long, default_value = "http://10.0.2.2:8000")]
        api: String,
    },
    /// Scan live hardware and match against catalog quirks and machine profiles
    Scan {
        #[arg(long)]
        json: bool,
        #[arg(long)]
        submit_api: Option<String>,
    },
    /// Generate /etc/nixos/flake.nix from a blueprint file or short code
    Generate {
        #[arg(long)]
        blueprint: String,
        #[arg(long)]
        output: PathBuf,
        #[arg(long, default_value = "http://10.0.2.2:8000")]
        api: String,
        #[arg(long, default_value = "ournix-host")]
        hostname: String,
        #[arg(long, default_value = "brian")]
        user: String,
        #[arg(long, default_value = "changeme")]
        password: String,
        #[arg(long = "ssh-key")]
        ssh_keys: Vec<String>,
        #[arg(long = "disk")]
        disks: Vec<String>,
        #[arg(long, default_value = "path:/etc/ournix/flake")]
        flake_url: String,
    },
    /// Unattended install from a blueprint file or short code
    Install {
        #[arg(long)]
        blueprint: String,
        #[arg(long, default_value = "http://10.0.2.2:8000")]
        api: String,
        #[arg(long, default_value = "ournix-host")]
        hostname: String,
        #[arg(long, default_value = "brian")]
        user: String,
        #[arg(long, default_value = "changeme")]
        password: String,
        #[arg(long = "ssh-key")]
        ssh_keys: Vec<String>,
        #[arg(long = "disk")]
        disks: Vec<String>,
        #[arg(long = "substituter")]
        substituters: Vec<String>,
        #[arg(long = "trusted-public-key")]
        trusted_public_keys: Vec<String>,
        #[arg(long)]
        substituters_only: bool,
        #[arg(long)]
        no_build: bool,
        #[arg(long)]
        dry_run: bool,
        #[arg(long)]
        yes: bool,
    },
    /// Re-evaluate installed /etc/ournix/manifest.json against current live hardware
    Rescan {
        #[arg(long, default_value = "/etc/ournix/manifest.json")]
        manifest: PathBuf,
    },
}

#[derive(Deserialize)]
struct InstalledManifest {
    #[serde(default)]
    quirks: Vec<String>,
}

fn load_blueprint_arg(bp_arg: &str, api_url: &str) -> Result<Blueprint> {
    let p = PathBuf::from(bp_arg);
    if p.is_file() {
        let raw = fs::read_to_string(&p)?;
        return Ok(serde_json::from_str(&raw)?);
    }
    fetch_blueprint(api_url, bp_arg)
}

fn parse_disk_overrides(entries: &[String]) -> Result<HashMap<String, String>> {
    let mut map = HashMap::new();
    for item in entries {
        let Some((role, desc)) = item.split_once('=') else {
            bail!("Invalid --disk '{}': expected ROLE=DESCRIPTOR_OR_PATH", item);
        };
        map.insert(role.trim().to_string(), desc.trim().to_string());
    }
    Ok(map)
}

fn prepare_generate_config(
    catalog: &Catalog,
    bp_arg: &str,
    api_url: &str,
    hostname: String,
    username: String,
    password: String,
    ssh_keys: Vec<String>,
    disk_args: &[String],
    flake_url: String,
) -> Result<GenerateConfig> {
    let mut bp = load_blueprint_arg(bp_arg, api_url)?;
    let facts = scan_live_hardware();
    let matched = match_hardware(catalog, &facts);

    if bp.machine.is_none() {
        bp.machine = matched.machine.clone();
    }
    for q in &matched.auto_quirks {
        if !bp.quirks.contains(q) {
            bp.quirks.push(q.clone());
        }
    }

    let overrides = parse_disk_overrides(disk_args)?;
    let dl = catalog
        .find_disk_layout(&bp.disk_layout)
        .ok_or_else(|| anyhow::anyhow!("Unknown disk layout '{}'", bp.disk_layout))?;
    let candidates = detect_block_devices()?;
    let disk_devices = resolve_disk_roles(&dl.roles, &candidates, &overrides)?;

    let validation = catalog.validate_blueprint(&bp);
    if !validation.errors.is_empty() {
        bail!("Blueprint validation failed: {}", validation.errors.join("; "));
    }

    Ok(GenerateConfig {
        hostname,
        username,
        password,
        ssh_keys,
        ournix_flake_url: flake_url,
        blueprint: bp,
        disk_devices,
        hardware: Some(matched),
    })
}

fn main() -> Result<()> {
    let cli = Cli::parse();
    let catalog = match &cli.catalog {
        Some(p) => Catalog::load_from_path(p)?,
        None => Catalog::load_default()?,
    };

    match cli.command {
        None => run_tui(catalog, "http://10.0.2.2:8000".to_string()),
        Some(Commands::Wizard { api }) => run_tui(catalog, api),
        Some(Commands::Scan { json, submit_api }) => {
            let facts = scan_live_hardware();
            let matched = match_hardware(&catalog, &facts);
            if let Some(api) = submit_api {
                let mut q = matched.auto_quirks.clone();
                q.extend(matched.opt_in_quirks.clone());
                submit_hardware_facts(&api, &facts, matched.machine.as_deref(), &q)?;
            }
            if json {
                println!("{}", serde_json::to_string_pretty(&matched)?);
            } else {
                println!(
                    "Arch: {} | Platform Family: {} | Suggested Platform: {}",
                    facts.arch, matched.platform_family, matched.suggested_platform
                );
                println!("DMI: {} / {} (chassis {})", facts.dmi.sys_vendor, facts.dmi.product_name, facts.dmi.chassis_type);
                println!("CPU: {}", facts.cpu_model);
                println!("PCI devices: {}", facts.pci_devices.len());
                println!("Matched machine: {}", matched.machine.as_deref().unwrap_or("(none)"));
                println!("Auto quirks: {:?}", matched.auto_quirks);
                println!("Opt-in quirks: {:?}", matched.opt_in_quirks);
                println!("Suggested compute: {:?}", matched.suggested_compute);
            }
            Ok(())
        }
        Some(Commands::Generate {
            blueprint,
            output,
            api,
            hostname,
            user,
            password,
            ssh_keys,
            disks,
            flake_url,
        }) => {
            let cfg = prepare_generate_config(
                &catalog,
                &blueprint,
                &api,
                hostname,
                user,
                password,
                ssh_keys,
                &disks,
                flake_url,
            )?;
            write_generated_config(&output, &cfg)?;
            println!("Generated Ournix configuration in {}", output.display());
            Ok(())
        }
        Some(Commands::Install {
            blueprint,
            api,
            hostname,
            user,
            password,
            ssh_keys,
            disks,
            substituters,
            trusted_public_keys,
            substituters_only,
            no_build,
            dry_run,
            yes,
        }) => {
            if !yes && !dry_run {
                bail!("Refusing unattended destructive install without --yes (or pass --dry-run)");
            }
            let cfg = prepare_generate_config(
                &catalog,
                &blueprint,
                &api,
                hostname,
                user,
                password,
                ssh_keys,
                &disks,
                "path:/etc/ournix/flake".to_string(),
            )?;
            let validation = catalog.validate_blueprint(&cfg.blueprint);
            if !validation.allow_auto_install && !dry_run {
                bail!(
                    "Platform '{}' disables unattended whole-disk install (allowAutoInstall = false) to protect externally managed partitions (e.g. macOS / Asahi m1n1 & U-Boot). Use `ournix generate` and install into a prepared partition instead.",
                    cfg.blueprint.platform
                );
            }
            let opts = InstallOptions {
                dry_run,
                substituters,
                trusted_public_keys,
                substituters_only,
                no_build,
                ..InstallOptions::default()
            };
            run_install(&cfg, &opts, |line| println!("{}", line))
        }
        Some(Commands::Rescan { manifest }) => {
            let raw = fs::read_to_string(&manifest)?;
            let installed: InstalledManifest = serde_json::from_str(&raw)?;
            let facts = scan_live_hardware();
            let (to_add, to_remove) = diff_quirks(&catalog, &facts, &installed.quirks);
            println!("Quirks to add:    {:?}", to_add);
            println!("Quirks to remove: {:?}", to_remove);
            Ok(())
        }
    }
}
