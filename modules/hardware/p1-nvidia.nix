{ config, lib, pkgs, ... }:

let
  cfg = config.hardware.thinkpadP1;
in
{
  config = lib.mkIf (cfg.enable && cfg.nvidia.enable) {
    # Intel Arc drives displays; NVIDIA RTX 3000 Ada is PRIME offload + compute
    services.xserver.videoDrivers = [
      "modesetting"
      "nvidia"
    ];

    hardware.nvidia = {
      modesetting.enable = true;
      open = true;
      powerManagement = {
        enable = true;
        finegrained = true;
      };
      nvidiaSettings = false;
      prime = {
        offload = {
          enable = true;
          enableOffloadCmd = true;
        };
        intelBusId = "PCI:0:2:0";
        nvidiaBusId = "PCI:1:0:0";
      };
    };

    # Remove NVIDIA USB xHCI, UCSI, and Audio PCI sub-devices so RTD3 D3cold works
    services.udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x0c0330", ATTR{remove}="1"
      ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x0c8000", ATTR{remove}="1"
      ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x040300", ATTR{remove}="1"
    '';

    # Skip NVIDIA helper daemons cleanly when booting the ISO inside a VM without a dGPU
    systemd.services.nvidia-powerd.unitConfig.ConditionPathExists = "/sys/bus/pci/devices/0000:01:00.0";

    # Ollama stays stopped by default and is managed on-demand via `power gpu on|off`
    services.ollama = {
      enable = true;
      package = if cfg.cuda.enable then pkgs.ollama-cuda else pkgs.ollama-vulkan;
    };
    systemd.services.ollama.wantedBy = lib.mkForce [ ];

    environment.systemPackages =
      if cfg.cuda.enable then
        [
          pkgs.llama-cpp-cuda
          pkgs.cudaPackages.cudatoolkit
        ]
      else
        [
          pkgs.llama-cpp
        ];
  };
}
