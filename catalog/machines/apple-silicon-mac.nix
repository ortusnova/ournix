{
  meta = {
    kind = "machine";
    id = "apple-silicon-mac";
    name = "Apple Silicon Mac (M1/M2/M3/M4)";
    description = "Apple Silicon laptop/desktop profile (Asahi Linux / nixos-apple-silicon) with power-profiles-daemon, Bluetooth, and Honeykrisp Vulkan recommendation.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "apple-silicon" "asahi" "mac" "aarch64" "m1" "m2" "m3" "m4" ];
    platforms = [ "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    isGeneric = false;
    match = {
      dmi = {
        sysVendor = "Apple Inc.";
        productNamePattern = "Mac*";
        boardNamePattern = null;
        chassisTypes = [ ];
      };
      deviceTreePrefix = "apple,";
    };
    quirks = [ ];
    recommendedCompute = [ "apple-asahi-vulkan" ];
    defaultDiskRoles = [
      { name = "root"; descriptor = "NVMe SSD"; }
    ];
  };

  nixosModule = { lib, ... }: {
    hardware.enableRedistributableFirmware = lib.mkDefault true;
    services.power-profiles-daemon.enable = lib.mkDefault true;
    hardware.bluetooth = {
      enable = lib.mkDefault true;
      powerOnBoot = lib.mkDefault true;
    };
  };
}
