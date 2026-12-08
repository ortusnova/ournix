{
  meta = {
    kind = "disk-layout";
    id = "single-disk-btrfs";
    name = "Single Disk Btrfs (1G ESP + Subvolumes)";
    description = "UEFI GPT layout with 1 GiB FAT32 ESP and zstd-compressed btrfs subvolumes (@, @nix, @home, @var, @var-log).";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "btrfs" "subvolumes" "uefi" "workstation" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    mode = "disko-create";
    bootloaders = [ "systemd-boot" "grub" "limine" ];
    roles = [
      { name = "root"; descriptor = "SSD"; }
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
              ESP = {
                priority = 1;
                type = "EF00";
                size = "1G";
                content = {
                  type = "filesystem";
                  format = "vfat";
                  mountpoint = "/boot";
                  mountOptions = [ "umask=0077" ];
                };
              };
              root = {
                priority = 2;
                size = "100%";
                content = {
                  type = "btrfs";
                  extraArgs = [ "-f" "-L" "ournix-root" ];
                  subvolumes = {
                    "/@" = { mountpoint = "/"; mountOptions = btrfsOpts; };
                    "/@nix" = { mountpoint = "/nix"; mountOptions = btrfsOpts; };
                    "/@home" = { mountpoint = "/home"; mountOptions = btrfsOpts; };
                    "/@var" = { mountpoint = "/var"; mountOptions = btrfsOpts; };
                    "/@var-log" = { mountpoint = "/var/log"; mountOptions = btrfsOpts; };
                  };
                };
              };
            };
          };
        };
      };
    };
}
