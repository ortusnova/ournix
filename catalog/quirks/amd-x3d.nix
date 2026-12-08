{
  meta = {
    kind = "quirk";
    id = "amd-x3d";
    name = "AMD 3D V-Cache & SMU Telemetry";
    description = "Configures AMD dual-CCD 3D V-Cache preference, active amd_pstate, IOMMU passthrough, nested KVM, and Ryzen SMU monitoring.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "amd" "cpu" "x3d" "ryzen" "performance" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    safety = "auto";
    rationale = "Dual-CCD 3D V-Cache CPUs (e.g. 7950X3D/9950X3D) benefit from preferring the V-Cache CCD via amd_3d_vcache and active amd_pstate.";
    match = {
      pciIds = [ ];
      pciVendor = null;
      usbIds = [ ];
      cpuModelRegex = "Ryzen.*X3D";
      chassisTypes = [ ];
    };
  };

  nixosModule = { lib, ... }: {
    imports = [ ../../modules/hardware/quirks/amd-x3d.nix ];
    hardware.quirks.amdX3d.enable = lib.mkDefault true;
  };
}
