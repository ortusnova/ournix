{
  self,
  nixpkgs,
  home-manager,
  disko,
  radiance,
  lib,
  pkgs,
  modulesPath,
  ...
}:

let
  taichi = self.nixosConfigurations.taichi.config.system.build;
  sshKeys = import ../taichi/ssh-keys.nix;

  installTaichi = pkgs.writeShellApplication {
    name = "install-taichi";
    runtimeInputs = with pkgs; [
      coreutils
      util-linux
      gnugrep
      nixos-install-tools
    ];
    text = ''
      if [[ $EUID -ne 0 ]]; then
        echo "Please run as root: sudo install-taichi $*" >&2
        exit 1
      fi

      AUTO_YES=false
      if [[ "''${1:-}" == "--yes" ]]; then
        AUTO_YES=true
      fi

      TARGET_DISK="/dev/disk/by-id/nvme-Samsung_SSD_9100_PRO_2TB_S7YCNJ0YB19321Z"
      EXPECTED_SERIAL="S7YCNJ0YB19321Z"

      if [[ ! -b "$TARGET_DISK" ]]; then
        echo "Error: expected Samsung 9100 PRO disk $TARGET_DISK not found." >&2
        lsblk -o NAME,SIZE,MODEL,SERIAL,FSTYPE,LABEL,PARTLABEL,MOUNTPOINT >&2
        exit 1
      fi

      ACTUAL_SERIAL="$(lsblk -dn -o SERIAL "$TARGET_DISK" | tr -d '[:space:]')"
      if [[ "$ACTUAL_SERIAL" != "$EXPECTED_SERIAL" ]]; then
        echo "Error: serial mismatch on $TARGET_DISK (got '$ACTUAL_SERIAL', expected '$EXPECTED_SERIAL'). Aborting for safety." >&2
        exit 1
      fi

      REAL_DISK="$(readlink -f "$TARGET_DISK")"
      if lsblk -nr -o MOUNTPOINT "$REAL_DISK" | grep -q '[^[:space:]]'; then
        echo "Error: one or more partitions on $REAL_DISK are currently mounted. Unmount them before installing:" >&2
        lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTLABEL,MOUNTPOINT "$REAL_DISK" >&2
        exit 1
      fi

      echo "========================================================================"
      echo "WARNING: Target drive is $REAL_DISK (Serial: $ACTUAL_SERIAL)"
      lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTLABEL,MOUNTPOINT "$REAL_DISK"
      echo ""
      echo "DATA LOSS WARNING: This drive previously held /mnt/nvme (~515 GiB:"
      echo "lindroid/, marketstore/, models/) and will be COMPLETELY WIPED into:"
      echo "  - 4 GiB   vfat  EFI  (/boot, systemd-boot)"
      echo "  - 100 GiB btrfs /    (@, @nix, @var, @var-log, @var-cache)"
      echo "  - 100 GiB raw   Talos slot (META 1M, STATE 100M, EPHEMERAL 102299M)"
      echo "  - Rest    xfs   /home"
      echo "========================================================================"

      if [[ "$AUTO_YES" != "true" ]]; then
        read -r -p "Type 'taichi' to wipe $REAL_DISK and install NixOS: " confirm
        if [[ "$confirm" != "taichi" ]]; then
          echo "Aborted."
          exit 1
        fi
      fi

      echo "==> Partitioning, formatting, and mounting $TARGET_DISK via disko..."
      ${taichi.diskoScript}

      echo "==> Installing taichi closure to /mnt..."
      nixos-install --no-root-passwd --system ${taichi.toplevel}

      echo "==> Copying flake to /mnt/etc/nixos-flake..."
      mkdir -p /mnt/etc/nixos-flake
      cp -a /etc/nixos-flake/. /mnt/etc/nixos-flake/

      cat <<'EOF'

==> Installation complete!
Post-install notes:
  1. Reboot into the Samsung 9100 PRO UEFI entry ('NixOS' / systemd-boot).
  2. Set a login password for brian:  sudo passwd brian
  3. Initialize the ROCm 10.0 vLLM venv as brian:  taichi-vllm-setup
  4. When ready for Talos dual-boot, copy the Talos UKI (.efi) onto the shared
     4 GiB EFI partition (/boot/EFI/Linux/) and add a systemd-boot loader entry;
     do NOT run talos.install.disk against the whole drive.
EOF
    '';
  };
in
{
  imports = [
    "${modulesPath}/installer/cd-dvd/installation-cd-minimal.nix"
    ../../modules/core
    ../../modules/hardware/taichi.nix
    home-manager.nixosModules.home-manager
  ];

  networking.hostName = "nixos-taichi-iso";

  # ZFS out-of-tree module is broken on Linux 7.3 in nixos-26.11 and unused here
  boot.supportedFilesystems.zfs = lib.mkForce false;

  hardware.taichi = {
    enable = true;
    mountModelsDrive = false;
  };

  # Enable headless SSH into the live ISO using brian's authorized keys
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };
  };

  users.users.nixos = {
    shell = pkgs.zsh;
    extraGroups = [
      "wheel"
      "video"
      "render"
      "kvm"
    ];
    openssh.authorizedKeys.keys = sshKeys;
  };

  users.users.root.openssh.authorizedKeys.keys = sshKeys;

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    users.nixos = import ../../home/server.nix;
  };

  isoImage = {
    squashfsCompression = "lz4";
    forceTextMode = true;
    volumeID = "NIXOS_TAICHI_2611";

    # Bake full offline taichi closure + flake inputs into the ISO
    storeContents = [
      taichi.toplevel
      taichi.diskoScript
      nixpkgs.outPath
      home-manager.outPath
      disko.outPath
      radiance.outPath
    ];
  };

  environment.etc."nixos-flake".source = self;

  environment.systemPackages = [
    installTaichi
  ];
}
