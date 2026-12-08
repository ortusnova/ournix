{
  meta = {
    kind = "platform";
    id = "x86_64-systemd-boot";
    name = "x86_64 UEFI (systemd-boot)";
    description = "Standard x86_64 UEFI platform using systemd-boot and Linux 7.3.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "x86_64" "uefi" "systemd-boot" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    bootloader = "systemd-boot";
  };

  nixosModule = { lib, pkgs, ... }: {
    boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_7_3;
    boot.loader.systemd-boot = {
      enable = lib.mkDefault true;
      configurationLimit = lib.mkDefault 20;
      consoleMode = lib.mkDefault "auto";
    };
    boot.loader.efi.canTouchEfiVariables = lib.mkDefault true;
  };
}
