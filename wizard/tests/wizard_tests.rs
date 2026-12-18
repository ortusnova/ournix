use ournix::catalog::{Blueprint, CachePolicy, Catalog, DiskRoleSpec, ModuleUnit, Tier1ArtSpec, Tier1ThemeSpec};
use ournix::disk::{is_virtual_non_target_disk, resolve_disk_roles, BlockDevice};
use ournix::generator::{render_flake_nix, write_generated_config, GenerateConfig};
use ournix::hardware::{diff_quirks, match_hardware, DmiInfo, HardwareFacts, PciDevice};
use ournix::installer::{run_install, InstallOptions};
use ournix::tui::{draw_ui, Screen, WizardState};
use ratatui::{backend::TestBackend, Terminal};
use crossterm::event::KeyCode;
use std::collections::HashMap;
use std::path::PathBuf;

fn load_test_catalog() -> Catalog {
    let path = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("testdata/catalog.json");
    Catalog::load_from_path(&path).expect("testdata/catalog.json should deserialize cleanly")
}

#[test]
fn test_catalog_validation_and_cache_policy() {
    let cat = load_test_catalog();

    // Valid stock workstation
    let ok_bp = Blueprint {
        platform: "x86_64-systemd-boot".into(),
        profile: "workstation-dev".into(),
        art: Some("midnight-plasma".into()),
        disk_layout: "single-disk-btrfs".into(),
        ..Default::default()
    };
    let res = cat.validate_blueprint(&ok_bp);
    assert!(res.errors.is_empty(), "unexpected errors: {:?}", res.errors);
    assert_eq!(res.cache_policy, CachePolicy::NixosCache);

    // Homelab cache escalation via patched Plasma art pack
    let homelab_bp = Blueprint {
        art: Some("arches-breeze-3col".into()),
        ..ok_bp.clone()
    };
    let res2 = cat.validate_blueprint(&homelab_bp);
    assert!(res2.errors.is_empty());
    assert_eq!(res2.cache_policy, CachePolicy::HomelabCache);

    // Local-build escalation via CUDA compute stack
    let cuda_bp = Blueprint {
        compute: vec!["nvidia-cuda".into()],
        ..ok_bp.clone()
    };
    assert_eq!(cat.validate_blueprint(&cuda_bp).cache_policy, CachePolicy::LocalBuild);

    // Conflict rejection: nvidia-vulkan + nvidia-cuda
    let conflict_bp = Blueprint {
        compute: vec!["nvidia-vulkan".into(), "nvidia-cuda".into()],
        ..ok_bp.clone()
    };
    assert!(!cat.validate_blueprint(&conflict_bp).errors.is_empty());

    // Requires rejection: module requiring a missing dependency
    let mut cat_with_dep = cat.clone();
    cat_with_dep.modules.push(ModuleUnit {
        id: "test-dependent-mod".into(),
        name: "Test Dependent".into(),
        description: "Synthetic module requiring server-inference".into(),
        category: "server".into(),
        platforms: vec!["x86_64-linux".into()],
        cache_policy: CachePolicy::NixosCache,
        requires: vec!["core".into(), "server-inference".into()],
        conflicts: vec![],
    });
    let req_bp = Blueprint {
        profile: "headless-server".into(),
        art: Some("minimal-terminal".into()),
        modules: vec!["test-dependent-mod".into()],
        ..Default::default()
    };
    let req_res = cat_with_dep.validate_blueprint(&req_bp);
    assert!(req_res.errors.iter().any(|e| e.contains("server-inference")));
}

#[test]
fn test_hardware_matching_thinkpad_taichi_and_vm() {
    let cat = load_test_catalog();

    // 1. ThinkPad P1 Gen 7
    let p1 = HardwareFacts {
        dmi: DmiInfo {
            sys_vendor: "LENOVO".into(),
            product_name: "21KWS3UJ00".into(),
            board_name: "21KWS3UJ00".into(),
            chassis_type: 10,
        },
        cpu_model: "Intel(R) Core(TM) Ultra 9 185H".into(),
        pci_devices: vec![
            PciDevice { slot: "00:02.0".into(), vendor: "8086".into(), device: "7d55".into(), class_hex: "030000".into() },
            PciDevice { slot: "01:00.0".into(), vendor: "10de".into(), device: "2838".into(), class_hex: "030200".into() },
            PciDevice { slot: "09:00.0".into(), vendor: "8086".into(), device: "272b".into(), class_hex: "028000".into() },
        ],
        usb_ids: vec!["8087:0036".into()],
        ..Default::default()
    };
    let m_p1 = match_hardware(&cat, &p1);
    assert_eq!(m_p1.machine.as_deref(), Some("thinkpad-p1-gen7"));
    assert!(m_p1.auto_quirks.contains(&"intel-wifi7-disable-be".to_string()));
    assert!(m_p1.auto_quirks.contains(&"intel-btusb-no-autosuspend".to_string()));
    assert!(m_p1.auto_quirks.contains(&"nvidia-rtd3-laptop".to_string()));
    assert!(m_p1.opt_in_quirks.contains(&"intel-i915-meteorlake-psr".to_string()));
    assert!(m_p1.opt_in_quirks.contains(&"lid-no-wakeup".to_string()));

    // 2. Taichi
    let taichi = HardwareFacts {
        dmi: DmiInfo {
            sys_vendor: "ASRock".into(),
            product_name: "X870 Taichi Creator".into(),
            board_name: "X870 Taichi Creator".into(),
            chassis_type: 3,
        },
        cpu_model: "AMD Ryzen 9 9950X3D 16-Core Processor".into(),
        pci_devices: vec![
            PciDevice { slot: "03:00.0".into(), vendor: "1002".into(), device: "7551".into(), class_hex: "030000".into() },
        ],
        usb_ids: vec![],
        ..Default::default()
    };
    let m_taichi = match_hardware(&cat, &taichi);
    assert_eq!(m_taichi.machine.as_deref(), Some("asrock-x870-taichi"));
    assert!(m_taichi.auto_quirks.contains(&"amd-x3d".to_string()));

    // 3. QEMU VM
    let vm = HardwareFacts {
        dmi: DmiInfo {
            sys_vendor: "QEMU".into(),
            product_name: "Standard PC (Q35 + ICH9, 2009)".into(),
            board_name: "".into(),
            chassis_type: 1,
        },
        ..Default::default()
    };
    let m_vm = match_hardware(&cat, &vm);
    assert_eq!(m_vm.machine.as_deref(), Some("vm"));

    // 4. Quirk diff for rescan
    let (add, remove) = diff_quirks(&cat, &taichi, &["intel-wifi7-disable-be".into()]);
    assert_eq!(add, vec!["amd-x3d".to_string()]);
    assert_eq!(remove, vec!["intel-wifi7-disable-be".to_string()]);
}

#[test]
fn test_disk_role_resolution() {
    let devs = vec![
        BlockDevice {
            name: "nvme0n1".into(),
            path: "/dev/nvme0n1".into(),
            size_bytes: 2_000_000_000_000,
            model: "Samsung SSD 9100 PRO 2TB".into(),
            vendor: "Samsung".into(),
            serial: "S7YCNJ0YB19321Z".into(),
            transport: "nvme".into(),
            rotational: false,
            removable: false,
            by_id_links: vec!["/dev/disk/by-id/nvme-Samsung_SSD_9100_PRO_2TB_S7YCNJ0YB19321Z".into()],
        },
        BlockDevice {
            name: "sda".into(),
            path: "/dev/sda".into(),
            size_bytes: 8_000_000_000_000,
            model: "ST8000DM004".into(),
            vendor: "Seagate".into(),
            serial: "WCT00001".into(),
            transport: "sata".into(),
            rotational: true,
            removable: false,
            by_id_links: vec!["/dev/disk/by-id/ata-ST8000DM004_WCT00001".into()],
        },
    ];

    let roles = vec![
        DiskRoleSpec { name: "root".into(), descriptor: "2TB NVMe SSD".into() },
        DiskRoleSpec { name: "bulk".into(), descriptor: "8TB SATA".into() },
    ];
    let resolved = resolve_disk_roles(&roles, &devs, &HashMap::new()).unwrap();
    assert_eq!(
        resolved.get("root").unwrap(),
        "/dev/disk/by-id/nvme-Samsung_SSD_9100_PRO_2TB_S7YCNJ0YB19321Z"
    );
    assert_eq!(
        resolved.get("bulk").unwrap(),
        "/dev/disk/by-id/ata-ST8000DM004_WCT00001"
    );

    // Reject overlapping claim
    let dup_roles = vec![
        DiskRoleSpec { name: "root".into(), descriptor: "Samsung".into() },
        DiskRoleSpec { name: "bulk".into(), descriptor: "NVMe".into() },
    ];
    assert!(resolve_disk_roles(&dup_roles, &devs, &HashMap::new()).is_err());

    assert!(is_virtual_non_target_disk("zram0"));
    assert!(is_virtual_non_target_disk("loop0"));
    assert!(!is_virtual_non_target_disk("vda"));
    assert!(!is_virtual_non_target_disk("nvme0n1"));
}

#[test]
fn test_flake_generation_and_dry_run_install() {
    let tmp = tempfile::tempdir().unwrap();
    let mut disk_devices = HashMap::new();
    disk_devices.insert("root".into(), "/dev/vda".into());

    let bp = Blueprint {
        name: "Test Server".into(),
        platform: "x86_64-grub-vm".into(),
        machine: Some("vm".into()),
        profile: "headless-server".into(),
        tier1_art: Some(Tier1ArtSpec {
            id: "neon-term".into(),
            name: "Neon Terminal".into(),
            desktop: "none".into(),
            apps: vec!["neovim".into(), "tmux".into()],
            ..Default::default()
        }),
        disk_layout: "single-disk-ext4".into(),
        ..Default::default()
    };

    let cfg = GenerateConfig {
        hostname: "e2e-box".into(),
        username: "brian".into(),
        password: "secret".into(),
        ssh_keys: vec!["ssh-ed25519 AAAAtest".into()],
        ournix_flake_url: "path:/etc/ournix/flake".into(),
        blueprint: bp,
        disk_devices,
        hardware: None,
    };

    write_generated_config(tmp.path(), &cfg).unwrap();
    let flake_text = render_flake_nix(&cfg);
    assert!(flake_text.contains("nixosConfigurations.e2e-box"));
    assert!(flake_text.contains("builtins.fromJSON (builtins.readFile ./tier1-art.json)"));
    assert!(tmp.path().join("tier1-art.json").is_file());
    assert!(tmp.path().join("blueprint.json").is_file());

    let mut logs = Vec::new();
    let opts = InstallOptions {
        dry_run: true,
        substituters: vec!["http://10.0.2.2:8085".into()],
        trusted_public_keys: vec!["ournix-local-1:AAAA".into()],
        substituters_only: true,
        no_build: true,
        ..Default::default()
    };
    run_install(&cfg, &opts, |l| logs.push(l.to_string())).unwrap();
    assert!(logs.iter().any(|l| l.contains("disko --yes-wipe-all-disks --mode destroy,format,mount")));
    assert!(logs.iter().any(|l| l.contains("max-jobs = 0")));
}

#[test]
fn test_ratatui_wizard_headless_navigation() {
    let cat = load_test_catalog();
    let mut state = WizardState::new(cat, "http://127.0.0.1:8000".into());
    let backend = TestBackend::new(100, 30);
    let mut terminal = Terminal::new(backend).unwrap();

    assert_eq!(state.screen, Screen::Welcome);
    terminal.draw(|f| draw_ui(f, &state)).unwrap();

    // Advance Welcome -> Hardware -> ProfileAndArt -> Disks -> Identity -> Review
    for expected in [
        Screen::Hardware,
        Screen::ProfileAndArt,
        Screen::Disks,
        Screen::Identity,
        Screen::Review,
    ] {
        state.handle_key(KeyCode::Enter);
        assert_eq!(state.screen, expected);
        terminal.draw(|f| draw_ui(f, &state)).unwrap();
    }
}

#[test]
fn test_multi_arch_platforms_and_apple_silicon_matching() {
    let cat = load_test_catalog();

    // 1. Apple Silicon M2 Mac matching (via DMI + aarch64)
    let mac = HardwareFacts {
        arch: "aarch64".into(),
        dmi: DmiInfo {
            sys_vendor: "Apple Inc.".into(),
            product_name: "Mac14,15".into(),
            board_name: "J415".into(),
            chassis_type: 9,
        },
        cpu_model: "Apple Silicon (implementer 0x61, part 0x032)".into(),
        device_tree_compatible: vec!["apple,j415".into(), "apple,t8112".into(), "apple,arm-platform".into()],
        device_tree_model: "Apple MacBook Air (15-inch, M2, 2023)".into(),
        ..Default::default()
    };
    let m_mac = match_hardware(&cat, &mac);
    assert_eq!(m_mac.platform_family, "apple-silicon");
    assert_eq!(m_mac.suggested_platform, "apple-silicon");
    assert_eq!(m_mac.machine.as_deref(), Some("apple-silicon-mac"));
    assert!(m_mac.opt_in_quirks.contains(&"apple-hid-pc-layout".to_string()));
    assert!(m_mac.suggested_compute.contains(&"apple-asahi-vulkan".to_string()));

    // 2. ARM64 QEMU/KVM virt VM
    let arm_vm = HardwareFacts {
        arch: "aarch64".into(),
        dmi: DmiInfo {
            sys_vendor: "QEMU".into(),
            product_name: "QEMU Virtual Machine".into(),
            board_name: "".into(),
            chassis_type: 1,
        },
        ..Default::default()
    };
    let m_arm_vm = match_hardware(&cat, &arm_vm);
    assert_eq!(m_arm_vm.platform_family, "aarch64");
    assert_eq!(m_arm_vm.suggested_platform, "aarch64-grub-vm");
    assert_eq!(m_arm_vm.machine.as_deref(), Some("vm"));

    // 3. Valid Apple Silicon blueprint (disables unattended whole-disk auto-install)
    let apple_bp = Blueprint {
        platform: "apple-silicon".into(),
        machine: Some("apple-silicon-mac".into()),
        quirks: vec!["apple-hid-pc-layout".into()],
        compute: vec!["apple-asahi-vulkan".into()],
        profile: "workstation-dev".into(),
        art: Some("midnight-plasma".into()),
        disk_layout: "single-disk-btrfs".into(),
        ..Default::default()
    };
    let apple_val = cat.validate_blueprint(&apple_bp);
    assert!(apple_val.errors.is_empty(), "unexpected errors: {:?}", apple_val.errors);
    assert_eq!(apple_val.system, "aarch64-linux");
    assert_eq!(apple_val.platform_family, "apple-silicon");
    assert!(!apple_val.allow_auto_install);

    // 4. Generated flake.nix uses aarch64-linux for aarch64/apple-silicon platforms
    let cfg = GenerateConfig {
        hostname: "mac-m2".into(),
        username: "brian".into(),
        password: "changeme".into(),
        ssh_keys: vec![],
        ournix_flake_url: "path:/etc/ournix/flake".into(),
        blueprint: apple_bp,
        disk_devices: HashMap::new(),
        hardware: Some(m_mac),
    };
    let flake = render_flake_nix(&cfg);
    assert!(flake.contains("system = \"aarch64-linux\";"));
    assert!(flake.contains("platform = \"apple-silicon\";"));

    // 5. Cross-arch mismatch rejected (x86_64-only compute on aarch64 platform)
    let mismatch_bp = Blueprint {
        platform: "aarch64-systemd-boot".into(),
        compute: vec!["nvidia-cuda".into()],
        profile: "headless-server".into(),
        art: Some("minimal-terminal".into()),
        disk_layout: "single-disk-ext4".into(),
        ..Default::default()
    };
    let mismatch_val = cat.validate_blueprint(&mismatch_bp);
    assert!(
        mismatch_val.errors.iter().any(|e| e.contains("does not support platform system 'aarch64-linux'")),
        "expected cross-arch error, got: {:?}",
        mismatch_val.errors
    );
}

#[test]
fn test_composable_wm_shell_theme_layering() {
    let cat = load_test_catalog();

    // 1. Cross-WM theme stacking: Nord Frost onto Plasma top-3col + KWin
    let plasma_nord = Blueprint {
        platform: "x86_64-systemd-boot".into(),
        profile: "workstation-dev".into(),
        wm: Some("kwin".into()),
        shell: Some("plasma-top-3col".into()),
        theme: Some("nord-frost".into()),
        disk_layout: "single-disk-btrfs".into(),
        ..Default::default()
    };
    let v1 = cat.validate_blueprint(&plasma_nord);
    assert!(v1.errors.is_empty(), "unexpected errors: {:?}", v1.errors);
    assert_eq!(v1.effective_wm.as_deref(), Some("kwin"));
    assert_eq!(v1.effective_shell.as_deref(), Some("plasma-top-3col"));
    assert_eq!(v1.effective_theme.as_deref(), Some("nord-frost"));
    assert_eq!(v1.cache_policy, CachePolicy::NixosCache);

    // 2. Same visual theme stacked onto Niri + Waybar/Fuzzel/Mako
    let niri_nord = Blueprint {
        wm: Some("niri".into()),
        shell: Some("waybar-fuzzel-mako".into()),
        theme: Some("nord-frost".into()),
        ..plasma_nord.clone()
    };
    let v2 = cat.validate_blueprint(&niri_nord);
    assert!(v2.errors.is_empty(), "unexpected errors: {:?}", v2.errors);
    assert_eq!(v2.effective_wm.as_deref(), Some("niri"));
    assert_eq!(v2.effective_shell.as_deref(), Some("waybar-fuzzel-mako"));
    assert_eq!(v2.effective_theme.as_deref(), Some("nord-frost"));

    // 3. Incompatible WM + Shell rejected cleanly
    let bad_combo = Blueprint {
        wm: Some("niri".into()),
        shell: Some("plasma-top-3col".into()),
        ..plasma_nord.clone()
    };
    let v3 = cat.validate_blueprint(&bad_combo);
    assert!(
        v3.errors.iter().any(|e| e.contains("incompatible with WM")),
        "expected incompatibility error, got: {:?}",
        v3.errors
    );

    // 4. Community Tier-1 Theme generation writes tier1-theme.json and references it
    let tmp = tempfile::tempdir().unwrap();
    let mut disk_devices = HashMap::new();
    disk_devices.insert("root".into(), "/dev/vda".into());
    let t1_bp = Blueprint {
        platform: "x86_64-systemd-boot".into(),
        profile: "workstation-dev".into(),
        wm: Some("niri".into()),
        shell: Some("waybar-fuzzel-mako".into()),
        tier1_theme: Some(Tier1ThemeSpec {
            id: "solar-dusk".into(),
            name: "Solar Dusk".into(),
            polarity: "dark".into(),
            ..Default::default()
        }),
        disk_layout: "single-disk-btrfs".into(),
        ..Default::default()
    };
    let cfg = GenerateConfig {
        hostname: "remix-box".into(),
        username: "brian".into(),
        password: "changeme".into(),
        ssh_keys: vec![],
        ournix_flake_url: "path:/etc/ournix/flake".into(),
        blueprint: t1_bp,
        disk_devices,
        hardware: None,
    };
    write_generated_config(tmp.path(), &cfg).unwrap();
    let flake_nix = render_flake_nix(&cfg);
    assert!(flake_nix.contains("wm = \"niri\";"));
    assert!(flake_nix.contains("shell = \"waybar-fuzzel-mako\";"));
    assert!(flake_nix.contains("builtins.fromJSON (builtins.readFile ./tier1-theme.json)"));
    assert!(tmp.path().join("tier1-theme.json").is_file());
}

#[test]
fn test_amd_rocm_10_1_and_radiance_profile() {
    let cat = load_test_catalog();

    // 1. Valid llm-inference-amd-radiance + amd-rocm-10-1 on asrock-x870-taichi
    let valid_bp = Blueprint {
        platform: "x86_64-systemd-boot".into(),
        machine: Some("asrock-x870-taichi".into()),
        compute: vec!["amd-vulkan".into(), "amd-rocm-10-1".into()],
        profile: "llm-inference-amd-radiance".into(),
        art: Some("minimal-terminal".into()),
        disk_layout: "taichi-dualboot".into(),
        ..Default::default()
    };
    let valid_res = cat.validate_blueprint(&valid_bp);
    assert!(valid_res.errors.is_empty(), "unexpected errors: {:?}", valid_res.errors);
    assert_eq!(valid_res.cache_policy, CachePolicy::HomelabCache);
    assert!(valid_res.effective_modules.contains(&"radiance-inference".to_string()));

    // 2. Missing amd-rocm-10-1 rejected when selecting llm-inference-amd-radiance
    let missing_rocm10 = Blueprint {
        compute: vec!["amd-vulkan".into()],
        ..valid_bp.clone()
    };
    let missing_res = cat.validate_blueprint(&missing_rocm10);
    assert!(
        missing_res.errors.iter().any(|e| e.contains("amd-rocm-10-1")),
        "expected missing amd-rocm-10-1 error, got: {:?}",
        missing_res.errors
    );

    // 3. Conflict between amd-rocm and amd-rocm-10-1 rejected
    let conflict_rocm = Blueprint {
        compute: vec!["amd-rocm".into(), "amd-rocm-10-1".into()],
        ..valid_bp.clone()
    };
    let conflict_res = cat.validate_blueprint(&conflict_rocm);
    assert!(
        !conflict_res.errors.is_empty(),
        "expected amd-rocm vs amd-rocm-10-1 conflict error"
    );

    // 4. asrock-x870-taichi hardware matching recommends amd-rocm-10-1
    let taichi = HardwareFacts {
        dmi: DmiInfo {
            sys_vendor: "ASRock".into(),
            product_name: "X870 Taichi Creator".into(),
            board_name: "X870 Taichi Creator".into(),
            chassis_type: 3,
        },
        cpu_model: "AMD Ryzen 9 9950X3D 16-Core Processor".into(),
        pci_devices: vec![
            PciDevice { slot: "03:00.0".into(), vendor: "1002".into(), device: "7551".into(), class_hex: "030000".into() },
        ],
        usb_ids: vec![],
        ..Default::default()
    };
    let matched = match_hardware(&cat, &taichi);
    assert_eq!(matched.machine.as_deref(), Some("asrock-x870-taichi"));
    assert!(matched.suggested_compute.contains(&"amd-rocm-10-1".to_string()));
}
