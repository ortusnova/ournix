{
  self,
  nixpkgs,
  home-manager,
  plasma-manager,
  disko,
  kde-kwin,
  kde-task-manager,
  lib,
  pkgs,
  modulesPath,
  ...
}:

let
  p1Vm = self.nixosConfigurations.p1-vm.config.system.build;

  installP1Vm = pkgs.writeShellApplication {
    name = "install-p1-vm";
    runtimeInputs = with pkgs; [
      coreutils
      util-linux
      nixos-install-tools
    ];
    text = ''
      if [[ $EUID -ne 0 ]]; then
        echo "Please run as root: sudo install-p1-vm $*" >&2
        exit 1
      fi

      AUTO_YES=false
      if [[ "''${1:-}" == "--yes" ]]; then
        AUTO_YES=true
      fi

      TARGET_DISK="/dev/vda"
      if [[ ! -b "$TARGET_DISK" ]]; then
        echo "Error: expected VM target disk $TARGET_DISK not found." >&2
        lsblk >&2
        exit 1
      fi

      if [[ "$AUTO_YES" != "true" ]]; then
        echo "WARNING: This will wipe $TARGET_DISK and install NixOS (p1-vm: GRUB2 + ext4)."
        lsblk "$TARGET_DISK"
        read -r -p "Type 'yes' to continue: " confirm
        if [[ "$confirm" != "yes" ]]; then
          echo "Aborted."
          exit 1
        fi
      fi

      echo "==> Partitioning, formatting, and mounting $TARGET_DISK via disko..."
      ${p1Vm.diskoScript}

      echo "==> Installing p1-vm closure to /mnt..."
      nixos-install --no-root-passwd --system ${p1Vm.toplevel}

      echo "==> Copying flake to /mnt/etc/nixos-flake..."
      mkdir -p /mnt/etc/nixos-flake
      cp -a /etc/nixos-flake/. /mnt/etc/nixos-flake/

      echo "==> Installation complete! You can now reboot into p1-vm."
    '';
  };
in
{
  imports = [
    "${modulesPath}/installer/cd-dvd/installation-cd-graphical-base.nix"
    ../../modules/core
    ../../modules/desktop/plasma.nix
    ../../modules/workstation
    ../../modules/hardware
    home-manager.nixosModules.home-manager
  ];

  networking.hostName = "nixos-p1";

  # Avoid Xen guest daemon failing on non-Xen hardware / QEMU KVM
  services.xe-guest-utilities.enable = lib.mkForce false;

  # ZFS out-of-tree module is broken on Linux 7.3 in nixos-26.11 and unused here
  boot.supportedFilesystems.zfs = lib.mkForce false;

  # Resolve duplicate definition between redis.nix and installation-device.nix
  boot.kernel.sysctl."vm.overcommit_memory" = lib.mkForce "1";

  # Enable both serial console (for QEMU/headless diagnostics) and graphical tty0
  boot.kernelParams = [
    "console=ttyS0,115200n8"
    "console=tty0"
  ];

  # Prefer fast squashfs compression for quick build & boot iteration
  isoImage = {
    squashfsCompression = "lz4";
    volumeID = "NIXOS_P1_2611";

    # Include the pre-built p1-vm closure + flake inputs for instant offline VM installs
    storeContents = [
      p1Vm.toplevel
      p1Vm.diskoScript
      nixpkgs.outPath
      home-manager.outPath
      plasma-manager.outPath
      disko.outPath
      kde-kwin.outPath
      kde-task-manager.outPath
    ];
  };

  # Embed the flake source inside the live ISO
  environment.etc."nixos-flake".source = self;

  # Auto-login live user into KDE Plasma 6.8 Wayland
  services.displayManager = {
    defaultSession = "plasma";
    autoLogin = {
      enable = true;
      user = "nixos";
    };
  };

  # Full ThinkPad P1 Gen 7 hardware, NVIDIA offload/RTD3, and power stack
  # (degrades gracefully when booted inside a QEMU VM)
  hardware.thinkpadP1.enable = true;

  # Bake all workstation dev services into the ISO without auto-starting them on live boot
  workstation.services.autoStart = false;

  environment.systemPackages = [
    installP1Vm
  ];

  users.users.nixos = {
    shell = pkgs.zsh;
    extraGroups = [
      "input"
      "libvirtd"
      "podman"
    ];
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    extraSpecialArgs = { inherit plasma-manager; };
    users.nixos = {
      imports = [
        ../../home
        self.homeModules.machines.thinkpad-p1-gen7
      ];
    };
  };
}
