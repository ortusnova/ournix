{ lib, ... }:

{
  imports = [
    ./quirks
    ./p1-gen7.nix
    ./p1-nvidia.nix
    ./p1-power.nix
    ./p1-edp-recovery.nix
  ];

  options.hardware.thinkpadP1 = {
    enable = lib.mkEnableOption "Lenovo ThinkPad P1 Gen 7 hardware, graphics, and power stack";

    nvidia.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable NVIDIA RTX 3000 Ada open driver, PRIME offload, and RTD3 power management.";
    };

    cuda.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Enable unfree CUDA toolkit and CUDA-accelerated inference packages
        (ollama-cuda, llama-cpp-cuda, cudatoolkit). Disabled by default for
        fast ISO iteration because unfree CUDA packages are not cached on
        cache.nixos.org; enable on bare-metal P1 or when using a CUDA cache.
      '';
    };

    displaylink.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Enable DisplayLink dock support (evdi + displaylink). Disabled by
        default because nixpkgs displaylink uses requireFile (manual download
        of displaylink-630.zip).
      '';
    };

    power.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable tuned + tuned-ppd custom P1 profiles, thermald, thinkfan, and the power CLI.";
    };

    edpRecovery.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable eDP panel recovery scripts (edp-watchdog and edp-recover) for Meteor Lake i915.";
    };
  };
}
