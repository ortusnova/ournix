{
  meta = {
    kind = "machine";
    id = "vm";
    name = "QEMU / KVM Virtual Machine";
    description = "Guest agent, SPICE clipboard/vdagent, and virtual console integration for QEMU/KVM virtual machines.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "vm" "qemu" "kvm" "virtual" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    isGeneric = false;
    match = {
      dmi = {
        sysVendor = "QEMU";
        productNamePattern = "*";
        boardNamePattern = null;
        chassisTypes = [ ];
      };
    };
    quirks = [ ];
    recommendedCompute = [ ];
    defaultDiskRoles = [
      { name = "root"; descriptor = "virtio"; }
    ];
  };

  nixosModule = { lib, pkgs, modulesPath, ... }: {
    imports = [ "${modulesPath}/profiles/qemu-guest.nix" ];
    services.qemuGuest.enable = lib.mkDefault true;
    services.spice-vdagentd.enable = lib.mkDefault true;
    boot.initrd.availableKernelModules = [
      "virtio_pci"
      "virtio_blk"
      "virtio_scsi"
      "virtio_net"
      "ahci"
      "xhci_pci"
      "sd_mod"
      "sr_mod"
    ];
    boot.kernelParams = [
      "console=tty0"
      (if pkgs.stdenv.hostPlatform.isAarch64 then "console=ttyAMA0,115200n8" else "console=ttyS0,115200n8")
    ];
  };
}
