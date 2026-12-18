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
    conflicts = [ "amd-rocm-10-1" ];
    cachePolicy = "nixos-cache";
    vendor = "amd";
    api = "rocm";
    match = {
      pciVendor = "1002";
    };
  };

  nixosModule = { lib, pkgs, ... }:
    let
      rocmEnv = pkgs.symlinkJoin {
        name = "amd-rocm-env";
        paths = with pkgs.rocmPackages; [
          clr
          hipblas
          hipblaslt
          hipcub
          hipsparselt
          rocblas
          rocsolver
          rocsparse
          rocwmma
          rocm-smi
          rocminfo
          amdsmi
          rocm-comgr
          rocm-device-libs
          rocr-debug-agent
          rocprofiler-register
          llvm.clang
          llvm.lld
        ];
      };
    in
    {
      hardware.graphics = {
        enable = lib.mkDefault true;
        extraPackages = with pkgs; [
          rocmPackages.clr.icd
        ];
      };

      systemd.tmpfiles.rules = [
        "L+ /opt/rocm - - - - ${rocmEnv}"
      ];

      environment.variables.ROCM_PATH = lib.mkDefault "/opt/rocm";

      environment.systemPackages = with pkgs; [
        rocmPackages.rocminfo
        rocmPackages.rocm-smi
        rocmPackages.amdsmi
        llama-cpp-rocm
      ];

      programs.nix-ld.libraries = with pkgs.rocmPackages; [
        clr
        rocm-runtime
        rocm-comgr
        rocprofiler-register
      ];
    };
}
