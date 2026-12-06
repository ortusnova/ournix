{ config, lib, pkgs, ... }:

let
  cfg = config.hardware.taichi;

  rocmEnv = pkgs.symlinkJoin {
    name = "taichi-rocm-env";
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
  options.hardware.taichi = {
    enable = lib.mkEnableOption "ASRock X870 Taichi Creator + Ryzen 9 9950X3D + Radeon AI PRO R9700 hardware stack";

    mountModelsDrive = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Mount existing 8TB SATA drive (LABEL=models) at /opt/models non-destructively.";
    };
  };

  config = lib.mkIf cfg.enable {
    hardware.cpu.amd.updateMicrocode = true;
    hardware.enableRedistributableFirmware = true;

    boot.initrd.availableKernelModules = [
      "nvme"
      "xhci_pci"
      "ahci"
      "usbhid"
      "usb_storage"
      "sd_mod"
      "r8169"
      "atlantic"
    ];

    boot.initrd.kernelModules = [ "amdgpu" ];

    boot.kernelModules = [
      "kvm-amd"
      "nct6683"
    ];

    boot.extraModprobeConfig = ''
      options kvm_amd nested=1
      options nct6683 force=1
    '';

    boot.kernelParams = [
      "console=ttyS0,115200n8"
      "console=tty0"
      "video=1920x1080"
      "loglevel=5"
      "systemd.show_status=auto"
      "transparent_hugepage=madvise"
      "amd_pstate=active"
      "amd_iommu=on"
      "iommu=pt"
      "amdgpu.noretry=0"
      "amdgpu.cwsr_enable=1"
      "amdgpu.gpu_recovery=1"
      "amdgpu.halt_if_hws_hang=0"
    ];

    hardware.graphics = {
      enable = true;
      enable32Bit = true;
      extraPackages = with pkgs; [
        rocmPackages.clr.icd
        mesa
        vulkan-loader
      ];
    };

    systemd.tmpfiles.rules = [
      "L+ /opt/rocm - - - - ${rocmEnv}"
    ];

    environment.variables = {
      ROCM_PATH = "/opt/rocm";
      MESA_VK_DEVICE_SELECT = "1002:7551!";
    };

    boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

    # Allow unprivileged perf profiling (used by mkts-profile@)
    boot.kernel.sysctl."kernel.perf_event_paranoid" = 1;

    environment.systemPackages = with pkgs; [
      lm_sensors
      nvtopPackages.amd
      amdgpu_top
      vulkan-tools
      nvme-cli
      pciutils
      usbutils
      dmidecode
      i2c-tools
      ryzenadj
      linuxPackages_7_3.cpupower
      linuxPackages_7_3.turbostat
      linuxPackages_7_3.perf
      zstd
      stress-ng
      sysbench
      smartmontools
      btrfs-progs
      xfsprogs
      dosfstools
      e2fsprogs
      parted
      gptfdisk
    ];

    fileSystems."/opt/models" = lib.mkIf cfg.mountModelsDrive {
      device = "/dev/disk/by-label/models";
      fsType = "ext4";
      options = [
        "nofail"
        "noatime"
      ];
    };
  };
}
