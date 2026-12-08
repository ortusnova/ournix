{
  meta = {
    kind = "platform";
    id = "aarch64-grub-vm";
    name = "ARM64 UEFI Removable (GRUB2 / VM)";
    description = "aarch64 UEFI platform with removable GRUB2 fallback (no NVRAM writes; ideal for ARM64 QEMU/KVM virt VMs and portable disks).";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "aarch64" "arm64" "uefi" "grub" "vm" "portable" ];
    family = "aarch64";
    arch = "aarch64";
    system = "aarch64-linux";
    platforms = [ "aarch64-linux" ];
    allowAutoInstall = true;
    console = "ttyAMA0,115200n8";
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    bootloader = "grub";
  };

  nixosModule = { lib, pkgs, ... }: {
    boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_7_3;
    boot.kernelParams = [
      "console=ttyAMA0,115200n8"
      "console=tty0"
    ];
    boot.loader.timeout = lib.mkDefault 2;
    boot.loader.grub = {
      enable = lib.mkDefault true;
      efiSupport = lib.mkDefault true;
      device = lib.mkDefault "nodev";
      efiInstallAsRemovable = lib.mkDefault true;
      extraConfig = lib.mkDefault ''
        serial --speed=115200 --unit=0 --word=8 --parity=no --stop=1
        terminal_input serial console
        terminal_output serial console
      '';
    };
    boot.loader.efi.canTouchEfiVariables = lib.mkDefault false;
  };
}
