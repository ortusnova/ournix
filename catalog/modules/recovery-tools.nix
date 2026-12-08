{
  meta = {
    kind = "module";
    id = "recovery-tools";
    name = "Storage, Crypto & Rescue Utilities";
    description = "btrfs-progs, mdadm, cryptsetup, tpm2-tss, sbctl, parted, disko, nvme-cli, smartmontools, testdisk, ddrescue, nmap, and tcpdump.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "recovery" "disk" "btrfs" "luks" "tpm2" "diagnostics" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ "core" ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    category = "core";
  };

  nixosModule = { ... }: {
    imports = [ ../../modules/workstation/recovery.nix ];
  };
}
