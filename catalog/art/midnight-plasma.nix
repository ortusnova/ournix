{
  meta = {
    kind = "art";
    id = "midnight-plasma";
    name = "Midnight Breeze Plasma";
    description = "Stock upstream KDE Plasma 6 Wayland dark desktop with JetBrains Mono, Alacritty, Firefox, and zero custom overlays (100% cache.nixos.org).";
    author = "ournix";
    license = "AGPL-3.0-or-later";
    tags = [ "kde" "plasma6" "dark" "stock" "cached" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    desktop = "plasma6";
    preview = {
      summary = "Clean dark KDE Plasma 6 desktop built purely from upstream nixpkgs binary cache.";
      palette = [ "#1b1e20" "#232629" "#3daee9" "#fcfcfc" ];
      fonts = [ "Noto Sans" "JetBrainsMono Nerd Font" ];
      apps = [ "firefox" "alacritty" "konsole" "dolphin" "kate" ];
      screenshots = [ ];
    };
  };

  nixosModule = { pkgs, ... }: {
    services.xserver.enable = true;
    services.displayManager.sddm = {
      enable = true;
      wayland.enable = true;
    };
    services.desktopManager.plasma6.enable = true;
    environment.plasma6.excludePackages = with pkgs.kdePackages; [
      plasma-welcome
    ];

    services.pulseaudio.enable = false;
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };

    hardware.enableRedistributableFirmware = true;
    fonts.packages = with pkgs; [
      noto-fonts
      noto-fonts-color-emoji
      nerd-fonts.jetbrains-mono
    ];

    environment.systemPackages = with pkgs; [
      firefox
      alacritty
      kdePackages.konsole
      kdePackages.dolphin
      kdePackages.kate
      kdePackages.ark
      kdePackages.spectacle
      wl-clipboard
    ];
  };

  homeModule = { plasma-manager, ... }: {
    imports = [ plasma-manager.homeModules.plasma-manager ];
    programs.plasma = {
      enable = true;
      overrideConfig = false;
      workspace = {
        colorScheme = "BreezeDark";
        theme = "breeze-dark";
        iconTheme = "breeze-dark";
      };
      configFile.plasma-welcomerc.General.ShouldShow = false;
    };
  };
}
