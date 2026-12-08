{
  meta = {
    kind = "machine";
    id = "generic-laptop";
    name = "Generic Laptop";
    description = "Fallback profile for laptops and notebooks: enables thermald, power-profiles-daemon, Bluetooth, and redistributable firmware.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "generic" "laptop" "power" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    isGeneric = true;
    match = {
      dmi = {
        sysVendor = null;
        productNamePattern = null;
        boardNamePattern = null;
        chassisTypes = [ 8 9 10 11 14 ];
      };
    };
    quirks = [ ];
    recommendedCompute = [ ];
    defaultDiskRoles = [
      { name = "root"; descriptor = "SSD"; }
    ];
  };

  nixosModule = { lib, pkgs, ... }: {
    hardware.enableRedistributableFirmware = lib.mkDefault true;
    services.power-profiles-daemon.enable = lib.mkDefault true;
    services.thermald.enable = lib.mkDefault pkgs.stdenv.hostPlatform.isx86_64;
    hardware.bluetooth = {
      enable = lib.mkDefault true;
      powerOnBoot = lib.mkDefault true;
    };
  };
}
