{
  meta = {
    kind = "platform";
    id = "apple-silicon";
    name = "Apple Silicon (M1/M2/M3/M4 · Asahi Boot Chain)";
    description = "Apple Silicon platform using the Asahi m1n1 -> U-Boot -> systemd-boot chain. Auto-partitioning is disabled to protect macOS, m1n1, and recovery partitions.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "apple-silicon" "asahi" "aarch64" "arm64" "m1" "m2" "m3" "m4" ];
    family = "apple-silicon";
    arch = "aarch64";
    system = "aarch64-linux";
    platforms = [ "aarch64-linux" ];
    allowAutoInstall = false;
    console = "ttyAMA0,115200n8";
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    bootloader = "systemd-boot";
  };

  nixosModule = { lib, ... }: {
    # Apple Silicon uses m1n1 -> U-Boot -> UEFI (systemd-boot).
    # U-Boot does not expose writable EFI NVRAM variables, so canTouchEfiVariables
    # must stay false. Pair with nixos-apple-silicon's apple-silicon-support module
    # in extraNixosModules for the Asahi kernel and peripheral firmware extraction.
    boot.kernelParams = [
      "console=ttyAMA0,115200n8"
      "console=tty0"
    ];
    boot.loader.systemd-boot = {
      enable = lib.mkDefault true;
      configurationLimit = lib.mkDefault 20;
    };
    boot.loader.efi.canTouchEfiVariables = lib.mkDefault false;
    hardware.enableRedistributableFirmware = lib.mkDefault true;
    zramSwap.enable = lib.mkDefault true;
  };
}
