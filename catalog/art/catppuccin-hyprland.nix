{
  meta = {
    kind = "art";
    id = "catppuccin-hyprland";
    name = "Catppuccin Mocha Hyprland";
    description = "Composed showcase: Hyprland dynamic tiling WM + Waybar/Fuzzel/Mako bar shell + Catppuccin Mocha pastel theme.";
    author = "ournix";
    license = "AGPL-3.0-or-later";
    tags = [ "hyprland" "wayland" "catppuccin" "tiling" "cached" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    wm = "hyprland";
    shell = "waybar-fuzzel-mako";
    theme = "catppuccin-mocha";
    desktop = "hyprland";
    preview = {
      summary = "Dynamic Hyprland Wayland composition with rounded Mocha Waybar, Fuzzel, Mako, and Alacritty.";
      palette = [ "#1e1e2e" "#313244" "#89b4fa" "#cba6f7" ];
      fonts = [ "Noto Sans" "JetBrainsMono Nerd Font" ];
      apps = [ "firefox" "alacritty" "waybar" "fuzzel" "mako" ];
      screenshots = [ "/screenshots/catppuccin-hyprland.svg" ];
    };
  };

  nixosModule = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      firefox
    ];
  };
}
