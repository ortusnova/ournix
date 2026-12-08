{
  meta = {
    kind = "disk-layout";
    id = "llm-workstation";
    name = "LLM Workstation (NVMe OS + Bulk SATA Models)";
    description = "Asymmetric two-disk layout: NVMe btrfs / + ext4 /home, and bulk SATA ext4 /opt/models for zero-fragmentation mmap model weights.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "nvme" "sata" "multi-disk" "ai" "models" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    mode = "disko-create";
    bootloaders = [ "systemd-boot" "limine" "grub" ];
    roles = [
      { name = "root"; descriptor = "NVMe SSD"; }
      { name = "bulk"; descriptor = "SATA"; }
    ];
  };

  diskoFn = { disks }:
    let
      btrfsOpts = [ "compress=zstd:1" "noatime" "ssd" "discard=async" ];
    in
    {
      disko.devices = {
        disk.root = {
          type = "disk";
          device = disks.root;
          content = {
            type = "gpt";
            partitions = {
              ESP = {
                priority = 1;
                type = "EF00";
                size = "2G";
                content = {
                  type = "filesystem";
                  format = "vfat";
                  mountpoint = "/boot";
                  mountOptions = [ "umask=0077" ];
                };
              };
              root = {
                priority = 2;
                size = "200G";
                content = {
                  type = "btrfs";
                  extraArgs = [ "-f" "-L" "ournix-root" ];
                  subvolumes = {
                    "/@" = { mountpoint = "/"; mountOptions = btrfsOpts; };
                    "/@nix" = { mountpoint = "/nix"; mountOptions = btrfsOpts; };
                    "/@var" = { mountpoint = "/var"; mountOptions = btrfsOpts; };
                    "/@var-log" = { mountpoint = "/var/log"; mountOptions = btrfsOpts; };
                  };
                };
              };
              home = {
                priority = 3;
                size = "100%";
                content = {
                  type = "filesystem";
                  format = "ext4";
                  mountpoint = "/home";
                  mountOptions = [ "noatime" ];
                };
              };
            };
          };
        };
        disk.bulk = {
          type = "disk";
          device = disks.bulk;
          content = {
            type = "gpt";
            partitions.models = {
              size = "100%";
              content = {
                type = "filesystem";
                format = "ext4";
                extraArgs = [ "-L" "models" ];
                mountpoint = "/opt/models";
                mountOptions = [ "noatime" ];
              };
            };
          };
        };
      };
    };
}
