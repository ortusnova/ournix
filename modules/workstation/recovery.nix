{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    # Filesystems, RAID, encryption, TPM2, Secure Boot
    btrfs-progs
    mdadm
    cryptsetup
    tpm2-tss
    sbctl
    parted
    gptfdisk
    dosfstools
    e2fsprogs
    lvm2
    efibootmgr
    disko

    # Storage & hardware diagnostics
    nvme-cli
    smartmontools
    hdparm
    testdisk
    ddrescue
    dmidecode
    lshw
    pciutils
    usbutils

    # Network & stress diagnostics
    nmap
    tcpdump
    wireguard-tools
    nfs-utils
    mc
    memtester
    stress
    iotop
  ];
}
