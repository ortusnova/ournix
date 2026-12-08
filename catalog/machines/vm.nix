{
  meta = {
    kind = "machine";
    id = "vm";
    name = "QEMU / KVM Virtual Machine";
    description = "Guest agent, SPICE clipboard/vdagent, and virtual console integration for QEMU/KVM virtual machines.";
    author = "brian";
    license = "MIT";
    tags = [ "vm" "qemu" "kvm" "virtual" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    isGeneric = false;
    match = {
      dmi = {
        sysVendor = "QEMU";
        productNamePattern = "Standard PC*";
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

  nixosModule = { lib, ... }: {
    services.qemuGuest.enable = lib.mkDefault true;
    services.spice-vdagentd.enable = lib.mkDefault true;
    boot.kernelParams = [
      "console=ttyS0,115200n8"
      "console=tty0"
    ];
  };
}
