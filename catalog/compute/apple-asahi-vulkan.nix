{
  meta = {
    kind = "compute";
    id = "apple-asahi-vulkan";
    name = "Apple Silicon Vulkan (Mesa Honeykrisp / Asahi)";
    description = "Apple Silicon GPU graphics + Vulkan 1.4 compute stack via Mesa Honeykrisp and vulkan-tools on Asahi Linux.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "apple-silicon" "asahi" "vulkan" "mesa" "honeykrisp" "gpu" "aarch64" ];
    platforms = [ "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    vendor = "apple";
    api = "vulkan";
    match = {
      pciVendor = null;
      deviceTreePrefix = "apple,";
    };
  };

  nixosModule = { lib, pkgs, ... }: {
    hardware.graphics = {
      enable = lib.mkDefault true;
      extraPackages = with pkgs; [
        mesa
        vulkan-loader
      ];
    };
    environment.systemPackages = with pkgs; [
      vulkan-tools
    ];
  };
}
