{
  meta = {
    kind = "platform";
    id = "x86_64-limine";
    name = "x86_64 UEFI/BIOS (Limine)";
    description = "x86_64 platform using the Limine bootloader (UEFI + BIOS fallback) and Linux 7.3.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "amd64" "x86_64" "uefi" "bios" "limine" ];
    family = "amd64";
    arch = "x86_64";
    system = "x86_64-linux";
    platforms = [ "x86_64-linux" ];
    allowAutoInstall = true;
    console = "ttyS0,115200n8";
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    bootloader = "limine";
  };

  nixosModule = { lib, pkgs, ... }: {
    boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_7_3;
    boot.loader.limine = {
      enable = lib.mkDefault true;
      efiSupport = lib.mkDefault true;
      maxGenerations = lib.mkDefault 20;
    };
    boot.loader.efi.canTouchEfiVariables = lib.mkDefault true;
  };
}
