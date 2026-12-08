{
  meta = {
    kind = "compute";
    id = "amd-vulkan";
    name = "AMD Vulkan Compute (RADV / Mesa)";
    description = "AMD GPU graphics + Vulkan compute stack (Mesa RADV, vulkan-tools, llama-cpp Vulkan). Works across all RDNA generations.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "amd" "vulkan" "mesa" "radv" "gpu" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    vendor = "amd";
    api = "vulkan";
    match = {
      pciVendor = "1002";
    };
  };

  nixosModule = { lib, pkgs, ... }: {
    hardware.graphics = {
      enable = lib.mkDefault true;
      enable32Bit = lib.mkDefault true;
      extraPackages = with pkgs; [
        mesa
        vulkan-loader
      ];
    };
    environment.systemPackages = with pkgs; [
      vulkan-tools
      llama-cpp-vulkan
    ];
  };
}
