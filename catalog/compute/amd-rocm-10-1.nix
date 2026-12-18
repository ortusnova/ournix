{
  meta = {
    kind = "compute";
    id = "amd-rocm-10-1";
    name = "AMD ROCm 10.1 (TheRock)";
    description = "AMD TheRock ROCm 10.1.0 SDK and runtime (/opt/rocm, OpenCL ICD, nix-ld libs) for Radiance and modern AMD GPU inference.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "amd" "rocm" "rocm-10.1" "hip" "ai" "gpu" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ "amd-rocm" ];
    cachePolicy = "homelab-cache";
    vendor = "amd";
    api = "rocm";
    match = {
      pciVendor = "1002";
    };
  };

  nixosModule = { self, lib, pkgs, ... }:
    let
      rocm10 = self.packages.${pkgs.stdenv.hostPlatform.system}.rocm-10-1;
      rocm10Icd = pkgs.writeTextDir "etc/OpenCL/vendors/amdocl64.icd" "${rocm10}/lib/libamdocl64.so\n";
    in
    {
      hardware.graphics = {
        enable = lib.mkDefault true;
        extraPackages = [ rocm10Icd ];
      };

      systemd.tmpfiles.rules = [
        "L+ /opt/rocm - - - - ${rocm10}"
      ];

      environment.variables.ROCM_PATH = lib.mkDefault "/opt/rocm";

      environment.systemPackages = with pkgs; [
        llama-cpp-rocm
      ];

      programs.nix-ld.libraries = [
        rocm10
      ];
    };
}
