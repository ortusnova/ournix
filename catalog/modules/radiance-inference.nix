{
  meta = {
    kind = "module";
    id = "radiance-inference";
    name = "Radiance AMD HIP Inference Server";
    description = "Radiance C++20/HIP inference server built against ROCm 10.1 (/opt/radiance + CLI) for supported AMD GPU generations (RDNA4, RDNA3.5, RDNA3, RDNA2, Vega 20, CDNA1).";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "ai" "llm" "inference" "radiance" "amd" "rocm" ];
    platforms = [ "x86_64-linux" ];
    requires = [ "core" "amd-rocm-10-1" ];
    conflicts = [ ];
    cachePolicy = "homelab-cache";
    category = "ai";
  };

  nixosModule = { self, pkgs, ... }:
    let
      radiancePkg = self.packages.${pkgs.stdenv.hostPlatform.system}.radiance;
    in
    {
      environment.systemPackages = [
        radiancePkg
      ];

      systemd.tmpfiles.rules = [
        "L+ /opt/radiance - - - - ${radiancePkg}"
      ];
    };
}
