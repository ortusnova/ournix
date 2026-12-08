{
  meta = {
    kind = "compute";
    id = "intel-vulkan";
    name = "Intel Arc / iGPU Vulkan & Media";
    description = "Intel graphics, Vulkan compute (ANV), VA-API media driver, and VPL runtime.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "intel" "vulkan" "arc" "vaapi" "gpu" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    vendor = "intel";
    api = "vulkan";
    match = {
      pciVendor = "8086";
    };
  };

  nixosModule = { lib, pkgs, ... }: {
    hardware.graphics = {
      enable = lib.mkDefault true;
      extraPackages = with pkgs; [
        intel-media-driver
        vpl-gpu-rt
        mesa
        vulkan-loader
      ];
    };
    environment.systemPackages = with pkgs; [
      vulkan-tools
      llama-cpp
    ];
  };
}
