{
  meta = {
    kind = "compute";
    id = "nvidia-vulkan";
    name = "NVIDIA Open Driver + Vulkan Compute";
    description = "NVIDIA open kernel driver with Vulkan compute (ollama-vulkan, llama-cpp) — cached on cache.nixos.org without unfree CUDA builds.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "nvidia" "vulkan" "open-driver" "gpu" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ "nvidia-cuda" ];
    cachePolicy = "nixos-cache";
    vendor = "nvidia";
    api = "vulkan";
    match = {
      pciVendor = "10de";
    };
  };

  nixosModule = { lib, pkgs, ... }: {
    services.xserver.videoDrivers = lib.mkDefault [ "nvidia" ];
    hardware.nvidia = {
      modesetting.enable = lib.mkDefault true;
      open = lib.mkDefault true;
      nvidiaSettings = lib.mkDefault false;
    };
    environment.systemPackages = with pkgs; [
      vulkan-tools
      llama-cpp
    ];
  };
}
