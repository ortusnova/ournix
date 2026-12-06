{ lib, pkgs, home-manager, ... }:

{
  imports = [
    ./disko.nix
    ../../modules/core
    ../../modules/hardware/taichi.nix
    ../../modules/server
    ../../modules/homelab
    home-manager.nixosModules.home-manager
  ];

  networking.hostName = "taichi";

  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 20;
    consoleMode = "auto";
  };
  boot.loader.efi.canTouchEfiVariables = lib.mkDefault true;

  hardware.taichi.enable = true;

  homelab.devHost.enable = true;
  homelab.ciRunner.enable = true;
  homelab.fleetBackup.enable = true;

  users.users.brian = {
    isNormalUser = true;
    shell = pkgs.zsh;
    linger = true;
    initialPassword = "changeme";
    extraGroups = [
      "wheel"
      "networkmanager"
      "video"
      "render"
      "kvm"
      "podman"
    ];
    subUidRanges = [
      {
        startUid = 100000;
        count = 65536;
      }
    ];
    subGidRanges = [
      {
        startGid = 100000;
        count = 65536;
      }
    ];
    openssh.authorizedKeys.keys = import ./ssh-keys.nix;
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    users.brian = import ../../home/taichi.nix;
  };
}
