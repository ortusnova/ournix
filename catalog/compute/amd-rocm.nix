{
  meta = {
    kind = "compute";
    id = "amd-rocm";
    name = "AMD ROCm / HIP Compute";
    description = "AMD ROCm/HIP runtime, CLR ICD, rocminfo, amdsmi, and llama-cpp-rocm for native HIP inference.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "amd" "rocm" "hip" "ai" "gpu" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    vendor = "amd";
    api = "rocm";
    match = {
      pciVendor = "1002";
    };
  };

  nixosModule = { lib, pkgs, ... }: {
    hardware.graphics = {
      enable = lib.mkDefault true;
      extraPackages = with pkgs; [
        rocmPackages.clr.icd
      ];
    };
    environment.systemPackages = with pkgs; [
      rocmPackages.rocminfo
      rocmPackages.rocm-smi
      rocmPackages.amdsmi
      llama-cpp-rocm
    ];
  };
}
