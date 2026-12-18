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

  nixosModule = { self, config, lib, pkgs, ... }:
    let
      cfg = config.services.radiance.package;
    in
    {
      options.services.radiance.package = lib.mkOption {
        type = lib.types.package;
        default = self.packages.${pkgs.stdenv.hostPlatform.system}.radiance;
        description = "Radiance inference server package to install at /opt/radiance and on PATH.";
      };

      config = {
        environment.systemPackages = [
          cfg
        ];

        systemd.tmpfiles.rules = [
          "L+ /opt/radiance - - - - ${cfg}"
        ];
      };
    };
}
