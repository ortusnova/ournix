use crate::generator::{write_generated_config, GenerateConfig};
use anyhow::{bail, Context, Result};
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

#[derive(Debug, Clone)]
pub struct InstallOptions {
    pub dry_run: bool,
    pub substituters: Vec<String>,
    pub trusted_public_keys: Vec<String>,
    pub substituters_only: bool,
    pub mount_root: PathBuf,
    pub ournix_flake_src: PathBuf,
}

impl Default for InstallOptions {
    fn default() -> Self {
        Self {
            dry_run: false,
            substituters: Vec::new(),
            trusted_public_keys: Vec::new(),
            substituters_only: false,
            mount_root: PathBuf::from("/mnt"),
            ournix_flake_src: PathBuf::from("/etc/ournix/flake"),
        }
    }
}

pub fn build_nix_config(opts: &InstallOptions) -> String {
    let mut lines = Vec::new();
    if !opts.substituters.is_empty() {
        let joined = opts.substituters.join(" ");
        if opts.substituters_only {
            lines.push(format!("substituters = {}", joined));
        } else {
            lines.push(format!("extra-substituters = {}", joined));
        }
    }
    if !opts.trusted_public_keys.is_empty() {
        lines.push(format!(
            "extra-trusted-public-keys = {}",
            opts.trusted_public_keys.join(" ")
        ));
    }
    if opts.substituters_only {
        lines.push("max-jobs = 0".to_string());
    }
    lines.join("\n")
}

fn copy_dir_recursive(src: &Path, dst: &Path) -> Result<()> {
    fs::create_dir_all(dst)?;
    for entry in fs::read_dir(src)? {
        let entry = entry?;
        let ty = entry.file_type()?;
        let target = dst.join(entry.file_name());
        if ty.is_dir() {
            copy_dir_recursive(&entry.path(), &target)?;
        } else if ty.is_symlink() {
            let link_target = fs::read_link(entry.path())?;
            if target.exists() {
                fs::remove_file(&target)?;
            }
            std::os::unix::fs::symlink(link_target, &target)?;
        } else {
            fs::copy(entry.path(), &target)?;
        }
    }
    Ok(())
}

fn run_logged<F: FnMut(&str)>(
    cmd_name: &str,
    args: &[&str],
    envs: &[(&str, &str)],
    log: &mut F,
) -> Result<()> {
    log(&format!("$ {} {}", cmd_name, args.join(" ")));
    let mut cmd = Command::new(cmd_name);
    cmd.args(args);
    for (k, v) in envs {
        if !v.is_empty() {
            cmd.env(k, v);
        }
    }
    let status = cmd
        .status()
        .with_context(|| format!("Failed to launch {}", cmd_name))?;
    if !status.success() {
        bail!("{} exited with status {}", cmd_name, status);
    }
    Ok(())
}

pub fn run_install<F: FnMut(&str)>(
    cfg: &GenerateConfig,
    opts: &InstallOptions,
    mut log: F,
) -> Result<()> {
    let stage_dir = PathBuf::from("/tmp/ournix-install-stage");
    if stage_dir.exists() {
        let _ = fs::remove_dir_all(&stage_dir);
    }
    write_generated_config(&stage_dir, cfg)?;

    let nix_config = build_nix_config(opts);
    let flake_ref = format!("{}#{}", stage_dir.display(), cfg.hostname);
    let target_flake_dir = opts.mount_root.join("etc/nixos");
    let target_flake_ref = format!("{}#{}", target_flake_dir.display(), cfg.hostname);

    log(&format!(
        "Staged flake for host '{}' at {}",
        cfg.hostname,
        stage_dir.display()
    ));

    if opts.dry_run {
        log(&format!("[dry-run] NIX_CONFIG:\n{}", nix_config));
        log(&format!(
            "[dry-run] disko --mode destroy,format,mount --flake {}",
            flake_ref
        ));
        log(&format!(
            "[dry-run] copy staged config -> {}",
            target_flake_dir.display()
        ));
        log(&format!(
            "[dry-run] nixos-install --no-root-passwd --root {} --flake {}",
            opts.mount_root.display(),
            target_flake_ref
        ));
        return Ok(());
    }

    let mut envs = Vec::new();
    if !nix_config.is_empty() {
        envs.push(("NIX_CONFIG", nix_config.as_str()));
    }

    log("==> Phase 1: Partitioning, formatting, and mounting disks via disko...");
    run_logged(
        "disko",
        &["--mode", "destroy,format,mount", "--flake", &flake_ref],
        &envs,
        &mut log,
    )?;

    log("==> Phase 2: Copying generated Ournix flake and hardware manifest to target...");
    let target_tmp = opts.mount_root.join("tmp");
    fs::create_dir_all(&target_tmp)?;
    copy_dir_recursive(&stage_dir, &target_flake_dir)?;

    if opts.ournix_flake_src.is_dir() {
        let target_ournix = opts.mount_root.join("etc/ournix/flake");
        copy_dir_recursive(&opts.ournix_flake_src, &target_ournix)?;
    }

    let tmpdir_str = target_tmp.to_string_lossy().to_string();
    envs.push(("TMPDIR", tmpdir_str.as_str()));

    log("==> Phase 3: Installing NixOS closure via nixos-install...");
    let mount_str = opts.mount_root.to_string_lossy().to_string();
    run_logged(
        "nixos-install",
        &[
            "--no-root-passwd",
            "--root",
            &mount_str,
            "--flake",
            &target_flake_ref,
        ],
        &envs,
        &mut log,
    )?;

    log("==> Installation complete!");
    Ok(())
}
