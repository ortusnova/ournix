{
  meta = {
    kind = "wm";
    id = "hyprland";
    name = "Hyprland (Dynamic Tiling Wayland)";
    description = "Dynamic tiling Wayland compositor with SDDM login, PipeWire audio, XDG portals, and smooth shader animations.";
    author = "ournix";
    license = "AGPL-3.0-or-later";
    tags = [ "hyprland" "wayland" "tiling" "cached" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    family = "hyprland";
    graphical = true;
  };

  nixosModule = { pkgs, ... }: {
    services.xserver.enable = true;

    services.displayManager.sddm = {
      enable = true;
      wayland.enable = true;
    };

    programs.hyprland.enable = true;

    xdg.portal = {
      enable = true;
      extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    };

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
      wl-clipboard
      swaybg
      swaylock
      libnotify
      xdg-utils
    ];
  };
}
