{
  meta = {
    kind = "wm";
    id = "niri";
    name = "Niri (Scrollable Tiling Wayland)";
    description = "Scrollable-tiling Wayland compositor with SDDM login, PipeWire audio, XDG portals, and xwayland-satellite support.";
    author = "ournix";
    license = "AGPL-3.0-or-later";
    tags = [ "niri" "wayland" "tiling" "scrollable" "cached" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    family = "niri";
    graphical = true;
  };

  nixosModule = { pkgs, ... }: {
    services.xserver.enable = true;

    services.displayManager.sddm = {
      enable = true;
      wayland.enable = true;
    };

    programs.niri.enable = true;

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
