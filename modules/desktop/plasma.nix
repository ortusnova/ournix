{ config, lib, pkgs, kde-kwin, kde-task-manager, ... }:

{
  nixpkgs.overlays = [
    (import ../../overlays/kde-patches.nix { inherit kde-kwin kde-task-manager; })
  ];

  services.xserver.enable = true;

  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
    settings.General.Numlock = "on";
  };

  services.desktopManager.plasma6.enable = true;

  environment.plasma6.excludePackages = with pkgs.kdePackages; [
    plasma-welcome
  ];

  # PipeWire audio stack + firmware
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  hardware.enableRedistributableFirmware = true;

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    nerd-fonts.jetbrains-mono
    nerd-fonts.dejavu-sans-mono
    hack-font
  ];

  environment.systemPackages = with pkgs; [
    # Browsers & terminals
    firefox
    chromium
    alacritty
    wezterm

    # KDE apps & desktop utilities
    kdePackages.konsole
    kdePackages.dolphin
    kdePackages.kate
    kdePackages.ark
    kdePackages.spectacle
    kdePackages.gwenview
    kdePackages.kdeconnect-kde
    kdePackages.partitionmanager
    kdePackages.kscreen

    # Wayland & hardware utilities
    wl-clipboard
    powertop
    libnotify
    xdg-utils
    mesa-demos
    vulkan-tools
  ];
}
