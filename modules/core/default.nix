{ config, lib, pkgs, nixpkgs, ... }:

{
  system.stateVersion = "26.11";

  nixpkgs.config.allowUnfree = true;

  nix.registry.nixpkgs.flake = nixpkgs;
  nix.nixPath = [ "nixpkgs=${nixpkgs}" ];
  nix.gc = {
    automatic = lib.mkDefault true;
    dates = lib.mkDefault "weekly";
    options = lib.mkDefault "--delete-older-than 14d";
  };

  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
    trusted-users = [ "root" "@wheel" ];
  };

  time.timeZone = "America/Denver";
  i18n.defaultLocale = "en_US.UTF-8";

  # Use Linux 7.3 consistently across both the live ISO and installed systems
  boot.kernelPackages = lib.mkForce pkgs.linuxPackages_7_3;

  zramSwap.enable = true;

  networking.networkmanager.enable = true;

  # mDNS (.local resolution) + systemd-resolved + firewall
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    openFirewall = true;
  };
  services.resolved.enable = true;
  networking.firewall.enable = true;

  services.openssh.enable = lib.mkDefault true;
  services.fwupd.enable = true;
  services.pcscd.enable = true;

  programs.zsh.enable = true;
  environment.pathsToLink = [ "/share/zsh" ];
  environment.localBinInPath = true;
  users.defaultUserShell = pkgs.zsh;

  security.polkit.enable = true;
}
