{
  meta = {
    kind = "machine";
    id = "generic-desktop";
    name = "Generic Desktop / Workstation";
    description = "Fallback profile for desktop and tower chassis with redistributable firmware and hardware graphics support.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "generic" "desktop" "workstation" ];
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
        chassisTypes = [ 3 4 5 6 7 ];
      };
    };
    quirks = [ ];
    recommendedCompute = [ ];
    defaultDiskRoles = [
      { name = "root"; descriptor = "NVMe SSD"; }
    ];
  };

  nixosModule = { lib, ... }: {
    hardware.enableRedistributableFirmware = lib.mkDefault true;
    hardware.graphics.enable = lib.mkDefault true;
  };
}
