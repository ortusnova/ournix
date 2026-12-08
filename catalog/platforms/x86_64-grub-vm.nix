{
  meta = {
    kind = "platform";
    id = "x86_64-grub-vm";
    name = "x86_64 UEFI Removable (GRUB2 / VM)";
    description = "x86_64 UEFI platform with removable GRUB2 fallback (no NVRAM writes; ideal for VMs and portable disks).";
    author = "brian";
    license = "MIT";
    tags = [ "x86_64" "uefi" "grub" "vm" "portable" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    bootloader = "grub";
  };

  nixosModule = { lib, pkgs, ... }: {
    boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_7_3;
    boot.loader.grub = {
      enable = lib.mkDefault true;
      efiSupport = lib.mkDefault true;
      device = lib.mkDefault "nodev";
      efiInstallAsRemovable = lib.mkDefault true;
    };
    boot.loader.efi.canTouchEfiVariables = lib.mkDefault false;
  };
}
