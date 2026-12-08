{
  meta = {
    kind = "compute";
    id = "nvidia-cuda";
    name = "NVIDIA CUDA Toolkit + Inference";
    description = "Unfree CUDA toolkit, llama-cpp-cuda, and ollama-cuda. Requires local compilation or a CUDA binary cache.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "nvidia" "cuda" "unfree" "ai" "gpu" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ "nvidia-vulkan" ];
    cachePolicy = "local-build";
    vendor = "nvidia";
    api = "cuda";
    match = {
      pciVendor = "10de";
    };
  };

  nixosModule = { lib, pkgs, ... }: {
    nixpkgs.config.allowUnfree = lib.mkDefault true;
    services.xserver.videoDrivers = lib.mkDefault [ "nvidia" ];
    hardware.nvidia = {
      modesetting.enable = lib.mkDefault true;
      open = lib.mkDefault true;
      nvidiaSettings = lib.mkDefault false;
    };
    environment.systemPackages = with pkgs; [
      cudaPackages.cudatoolkit
      llama-cpp-cuda
    ];
  };
}
