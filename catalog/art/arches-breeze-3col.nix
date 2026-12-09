{
  meta = {
    kind = "art";
    id = "arches-breeze-3col";
    name = "Arches 3-Column Plasma";
    description = "Composed showcase: Arches-patched KWin + 3-Column Top Panel Shell + Arches Breeze Contrast theme with curated desktop apps.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "kde" "plasma6" "wayland" "tiling" "patched" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "homelab-cache";
    wm = "kwin-arches-patched";
    shell = "plasma-top-3col";
    theme = "arches-breeze";
    desktop = "kwin";
    preview = {
      summary = "Patched KWin + Plasma 6 3-column top panel + Breeze contrast theme & GreenOnBlack Konsole.";
      palette = [ "#eff0f1" "#232629" "#3daee9" "#2ecc71" ];
      fonts = [ "Noto Sans" "DejaVuSansM Nerd Font Mono" ];
      apps = [ "firefox" "chromium" "konsole" "wezterm" "dolphin" "kate" ];
      screenshots = [ "/screenshots/arches-breeze-3col.svg" ];
    };
  };

  nixosModule = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      firefox
      chromium
      alacritty
      wezterm
      kdePackages.kdeconnect-kde
      kdePackages.partitionmanager
    ];
  };
}
