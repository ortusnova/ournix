{
  meta = {
    kind = "machine";
    id = "asrock-x870-taichi";
    name = "ASRock X870 Taichi Creator";
    description = "Ryzen 9 9950X3D + Radeon AI PRO R9700 (gfx1201) workstation/inference host with nct6683 sensors, ROCm env, and ZRAM tuning.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "asrock" "amd" "x3d" "rocm" "gfx1201" "server" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    isGeneric = false;
    match = {
      dmi = {
        sysVendor = "ASRock";
        productNamePattern = "*X870 Taichi*";
        boardNamePattern = "*X870 Taichi*";
        chassisTypes = [ ];
      };
    };
    quirks = [ "amd-x3d" ];
    recommendedCompute = [ "amd-vulkan" "amd-rocm-10-1" ];
    defaultDiskRoles = [
      { name = "root"; descriptor = "2TB NVMe SSD"; }
    ];
  };

  nixosModule = { lib, ... }: {
    imports = [ ../../modules/hardware/taichi.nix ];
    hardware.taichi.enable = lib.mkDefault true;
  };
}
