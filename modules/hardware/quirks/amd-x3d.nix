{ config, lib, pkgs, ... }:

let
  cfg = config.hardware.quirks.amdX3d;
in
{
  options.hardware.quirks.amdX3d = {
    enable = lib.mkEnableOption "AMD Ryzen dual-CCD 3D V-Cache CPU tuning, power management, and SMU telemetry";

    mode = lib.mkOption {
      type = lib.types.enum [ "cache" "frequency" ];
      default = "cache";
      description = ''
        AMD 3D V-Cache performance optimizer mode (amd_3d_vcache.x3d_mode).
        Setting "cache" flips CPPC amd_pstate_prefcore_ranking so the 3D V-Cache
        CCD (96 MiB L3) is preferred by EEVDF while letting the frequency CCD sleep
        at idle and light loads.
      '';
    };

    ryzenSmu.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Enable programs.ryzen-monitor-ng, which installs the ryzen-monitor-ng CLI
        and loads the hardware.cpu.amd.ryzen-smu kernel module for SMU telemetry.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    hardware.cpu.amd.updateMicrocode = true;

    boot.kernelModules = [ "kvm-amd" ];

    boot.extraModprobeConfig = ''
      options kvm_amd nested=1
      options amd_3d_vcache x3d_mode=${cfg.mode}
    '';

    boot.kernelParams = [
      "amd_pstate=active"
      "amd_iommu=on"
      "iommu=pt"
    ];

    # Apply x3d_mode immediately on switch without requiring a reboot; w- no-ops cleanly if absent
    systemd.tmpfiles.rules = [
      "w- /sys/bus/platform/drivers/amd_x3d_vcache/AMDI0101:00/amd_x3d_mode - - - - ${cfg.mode}"
    ];

    programs.ryzen-monitor-ng.enable = lib.mkIf cfg.ryzenSmu.enable true;

    environment.systemPackages = [
      pkgs.ryzenadj
      config.boot.kernelPackages.cpupower
      config.boot.kernelPackages.turbostat
      config.boot.kernelPackages.perf
    ];
  };
}
