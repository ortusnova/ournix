{ pkgs, home-manager, plasma-manager, ... }:

{
  imports = [
    ./disko.nix
    ../../modules/core
    ../../modules/desktop/plasma.nix
    ../../modules/workstation
    ../../modules/hardware
    home-manager.nixosModules.home-manager
  ];

  networking.hostName = "p1-vm";

  # Clean UEFI GRUB2 + ext4 boot for VM target
  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    device = "nodev";
    efiInstallAsRemovable = true;
  };
  boot.loader.efi.canTouchEfiVariables = false;

  # VM guest integration
  services.qemuGuest.enable = true;
  services.spice-vdagentd.enable = true;

  # Bare-metal ThinkPad P1 hardware stack stays disabled in VM target
  hardware.thinkpadP1.enable = false;

  # Avoid nesting libvirtd inside the VM target by default
  workstation.libvirt.enable = false;

  users.users.brian = {
    isNormalUser = true;
    shell = pkgs.zsh;
    initialPassword = "changeme";
    extraGroups = [
      "wheel"
      "networkmanager"
      "video"
      "input"
      "podman"
    ];
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    extraSpecialArgs = { inherit plasma-manager; };
    users.brian = import ../../home;
  };
}
