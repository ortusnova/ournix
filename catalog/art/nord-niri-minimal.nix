{
  meta = {
    kind = "art";
    id = "nord-niri-minimal";
    name = "Nord Frost Niri";
    description = "Composed showcase: Niri scrollable tiling WM + Waybar/Fuzzel/Mako bar shell + Nord Frost Arctic theme, 100% cache.nixos.org.";
    author = "ournix";
    license = "AGPL-3.0-or-later";
    tags = [ "niri" "wayland" "nord" "minimal" "cached" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    wm = "niri";
    shell = "waybar-fuzzel-mako";
    theme = "nord-frost";
    desktop = "niri";
    preview = {
      summary = "Scrollable Wayland tiling on Niri with Waybar, Fuzzel, Mako, and Nord Frost colors.";
      palette = [ "#2e3440" "#3b4252" "#88c0d0" "#a3be8c" ];
      fonts = [ "Noto Sans" "JetBrainsMono Nerd Font" ];
      apps = [ "firefox" "alacritty" "waybar" "fuzzel" "mako" ];
      screenshots = [ "/screenshots/nord-niri-minimal.svg" ];
    };
  };

  nixosModule = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      firefox
    ];
  };
}
