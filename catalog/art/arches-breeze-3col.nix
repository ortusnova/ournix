{
  meta = {
    kind = "art";
    id = "arches-breeze-3col";
    name = "Arches 3-Column Plasma";
    description = "KDE Plasma 6.8 Wayland with 3-column KWin tiling, top panel, BreezeLight/Dark mix, GreenOnBlack Konsole, and custom KWin/TaskManager patches.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "kde" "plasma6" "wayland" "tiling" "patched" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "homelab-cache";
    desktop = "plasma6";
    preview = {
      summary = "Custom-patched KDE Plasma 6 with 3-column horizontal tiling, top floating-free panel, 2x2 virtual desktops, and GreenOnBlack Konsole.";
      palette = [ "#eff0f1" "#232629" "#3daee9" "#2ecc71" ];
      fonts = [ "Noto Sans" "DejaVuSansM Nerd Font Mono" ];
      apps = [ "firefox" "chromium" "konsole" "wezterm" "dolphin" "kate" ];
      screenshots = [ ];
    };
  };

  nixosModule = { ... }: {
    imports = [ ../../modules/desktop/plasma.nix ];
  };

  homeModule = { plasma-manager, ... }: {
    imports = [
      plasma-manager.homeModules.plasma-manager
      ../../home/plasma.nix
    ];
  };
}
