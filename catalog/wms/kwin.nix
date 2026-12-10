{
  meta = {
    kind = "wm";
    id = "kwin";
    name = "KWin (KDE Plasma 6 Wayland)";
    description = "Upstream KDE Plasma 6 Wayland compositor with SDDM, PipeWire, portals, and full nixpkgs binary cache support.";
    author = "ournix";
    license = "AGPL-3.0-or-later";
    tags = [ "kde" "plasma6" "kwin" "wayland" "cached" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    family = "kwin";
    graphical = true;
  };

  nixosModule = { pkgs, ... }: {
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
      noto-fonts-color-emoji
      nerd-fonts.jetbrains-mono
      nerd-fonts.dejavu-sans-mono
      hack-font
    ];

    environment.systemPackages = with pkgs; [
      kdePackages.konsole
      kdePackages.dolphin
      kdePackages.kate
      kdePackages.ark
      kdePackages.spectacle
      kdePackages.gwenview
      kdePackages.kscreen
      wl-clipboard
      libnotify
      xdg-utils
    ];
  };
}
