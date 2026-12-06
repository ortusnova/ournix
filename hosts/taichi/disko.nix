{ lib, ... }:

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
    disk = {
      main = {
        type = "disk";
        device = lib.mkDefault "/dev/disk/by-id/nvme-Samsung_SSD_9100_PRO_2TB_S7YCNJ0YB19321Z";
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
                extraArgs = [
                  "-F"
                  "32"
                  "-n"
                  "TAICHI_EFI"
                ];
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
                extraArgs = [
                  "-f"
                  "-L"
                  "nixos-root"
                ];
                subvolumes = {
                  "/@" = {
                    mountpoint = "/";
                    mountOptions = btrfsOpts;
                  };
                  "/@nix" = {
                    mountpoint = "/nix";
                    mountOptions = btrfsOpts;
                  };
                  "/@var" = {
                    mountpoint = "/var";
                    mountOptions = btrfsOpts;
                  };
                  "/@var-log" = {
                    mountpoint = "/var/log";
                    mountOptions = btrfsOpts;
                  };
                  "/@var-cache" = {
                    mountpoint = "/var/cache";
                    mountOptions = btrfsOpts;
                  };
                };
              };
            };

            # 100 GiB (102400 MiB) reserved for Talos Linux via GPT PARTLABELs
            talos-meta = {
              priority = 3;
              label = "META";
              type = "8300";
              size = "1M";
            };

            talos-state = {
              priority = 4;
              label = "STATE";
              type = "8300";
              size = "100M";
            };

            talos-ephemeral = {
              priority = 5;
              label = "EPHEMERAL";
              type = "8300";
              size = "102299M";
            };

            home = {
              priority = 6;
              label = "nixos-home";
              size = "100%";
              content = {
                type = "filesystem";
                format = "xfs";
                extraArgs = [
                  "-f"
                  "-L"
                  "nixos-home"
                ];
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
