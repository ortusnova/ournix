{
  meta = {
    kind = "platform";
    id = "x86_64-grub-vm";
    name = "x86_64 UEFI Removable (GRUB2 / VM)";
    description = "x86_64 UEFI platform with removable GRUB2 fallback (no NVRAM writes; ideal for VMs and portable disks).";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "amd64" "x86_64" "uefi" "grub" "vm" "portable" ];
    family = "amd64";
    arch = "x86_64";
    system = "x86_64-linux";
    platforms = [ "x86_64-linux" ];
    allowAutoInstall = true;
    console = "ttyS0,115200n8";
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    bootloader = "grub";
  };

  nixosModule = { lib, pkgs, ... }: {
    boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_7_3;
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
