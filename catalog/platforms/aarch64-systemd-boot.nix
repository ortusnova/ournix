{
  meta = {
    kind = "platform";
    id = "aarch64-systemd-boot";
    name = "ARM64 Generic UEFI (systemd-boot)";
    description = "Standard aarch64 UEFI platform (ARM servers, SBCs with EDK2 UEFI) using systemd-boot and Linux 7.3.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "aarch64" "arm64" "uefi" "systemd-boot" ];
    family = "aarch64";
    arch = "aarch64";
    system = "aarch64-linux";
    platforms = [ "aarch64-linux" ];
    allowAutoInstall = true;
    console = "ttyAMA0,115200n8";
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    bootloader = "systemd-boot";
  };

  nixosModule = { lib, pkgs, ... }: {
    boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_7_3;
    boot.kernelParams = [
      "console=ttyAMA0,115200n8"
      "console=tty0"
    ];
    boot.loader.systemd-boot = {
      enable = lib.mkDefault true;
      configurationLimit = lib.mkDefault 20;
      consoleMode = lib.mkDefault "auto";
    };
    boot.loader.efi.canTouchEfiVariables = lib.mkDefault true;
  };
}
