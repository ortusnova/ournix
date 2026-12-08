{
  meta = {
    kind = "quirk";
    id = "nvidia-rtd3-laptop";
    name = "NVIDIA RTD3 Dynamic Power Management";
    description = "Enables fine-grained Runtime D3 (D3cold) power management for hybrid NVIDIA laptops so the dGPU powers down to ~0W when idle.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "nvidia" "rtd3" "power" "laptop" "hybrid-gpu" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    safety = "auto";
    rationale = "Requires removing NVIDIA xHCI, UCSI, and HDAudio PCI sub-functions alongside fine-grained powerManagement so D3cold engages.";
    match = {
      pciIds = [ ];
      pciVendor = "10de";
      usbIds = [ ];
      cpuModelRegex = null;
      chassisTypes = [ 8 9 10 11 14 ];
    };
  };

  nixosModule = { lib, ... }: {
    hardware.nvidia.powerManagement = {
      enable = lib.mkDefault true;
      finegrained = lib.mkDefault true;
    };

    # Remove NVIDIA USB xHCI, UCSI, and Audio PCI sub-devices so RTD3 D3cold works
    services.udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x0c0330", ATTR{remove}="1"
      ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x0c8000", ATTR{remove}="1"
      ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x040300", ATTR{remove}="1"
    '';
  };
}
