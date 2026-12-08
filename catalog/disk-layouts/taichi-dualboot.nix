{
  meta = {
    kind = "disk-layout";
    id = "taichi-dualboot";
    name = "Taichi Dual-Boot (4G EFI + 100G Btrfs + 100G Talos + XFS /home)";
    description = "Production dual-boot layout reserving 100 GiB GPT PARTLABELs (META/STATE/EPHEMERAL) for Talos Linux alongside btrfs / and XFS /home.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "btrfs" "xfs" "talos" "dual-boot" "taichi" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    mode = "disko-create";
    bootloaders = [ "systemd-boot" ];
    roles = [
      { name = "root"; descriptor = "2TB Samsung NVMe"; }
    ];
  };

  diskoFn = { disks }:
    let
      btrfsOpts = [
        "compress=zstd:1"
        "noatime"
        "ssd"
        "discard=async"
        "space_cache=v2"
      ];
    in
    {
      disko.devices = {
        disk.main = {
          type = "disk";
          device = disks.root;
          content = {
            type = "gpt";
            partitions = {
              EFI = {
                priority = 1;
                label = "EFI";
                type = "EF00";
                size = "4G";
                content = {
                  type = "filesystem";
                  format = "vfat";
                  extraArgs = [ "-F" "32" "-n" "TAICHI_EFI" ];
                  mountpoint = "/boot";
                  mountOptions = [ "umask=0077" ];
                };
              };
              root = {
                priority = 2;
                label = "nixos-root";
                size = "100G";
                content = {
                  type = "btrfs";
                  extraArgs = [ "-f" "-L" "nixos-root" ];
                  subvolumes = {
                    "/@" = { mountpoint = "/"; mountOptions = btrfsOpts; };
                    "/@nix" = { mountpoint = "/nix"; mountOptions = btrfsOpts; };
                    "/@var" = { mountpoint = "/var"; mountOptions = btrfsOpts; };
                    "/@var-log" = { mountpoint = "/var/log"; mountOptions = btrfsOpts; };
                    "/@var-cache" = { mountpoint = "/var/cache"; mountOptions = btrfsOpts; };
                  };
                };
              };
              talos-meta = { priority = 3; label = "META"; type = "8300"; size = "1M"; };
              talos-state = { priority = 4; label = "STATE"; type = "8300"; size = "100M"; };
              talos-ephemeral = { priority = 5; label = "EPHEMERAL"; type = "8300"; size = "102299M"; };
              home = {
                priority = 6;
                label = "nixos-home";
                size = "100%";
                content = {
                  type = "filesystem";
                  format = "xfs";
                  extraArgs = [ "-f" "-L" "nixos-home" ];
                  mountpoint = "/home";
                  mountOptions = [ "noatime" ];
                };
              };
            };
          };
        };
      };
    };
}
