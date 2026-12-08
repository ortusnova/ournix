{
  meta = {
    kind = "disk-layout";
    id = "single-disk-ext4";
    name = "Single Disk (512M ESP + ext4 /)";
    description = "Clean UEFI GPT layout with a 512 MiB FAT32 ESP (/boot) and ext4 root filesystem filling the drive.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "ext4" "uefi" "vm" "simple" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    mode = "disko-create";
    bootloaders = [ "systemd-boot" "grub" "limine" ];
    roles = [
      { name = "root"; descriptor = "disk"; }
    ];
  };

  diskoFn = { disks }: {
    disko.devices = {
      disk.main = {
        type = "disk";
        device = disks.root;
        content = {
          type = "gpt";
          partitions = {
            ESP = {
              type = "EF00";
              size = "512M";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                mountOptions = [ "umask=0077" ];
              };
            };
            root = {
              size = "100%";
              content = {
                type = "filesystem";
                format = "ext4";
                mountpoint = "/";
              };
            };
          };
        };
      };
    };
  };
}
