{
  meta = {
    kind = "art";
    id = "midnight-plasma";
    name = "Midnight Breeze Plasma";
    description = "Composed showcase: Upstream KWin + Stock Plasma 6 Shell + Midnight Breeze dark theme, 100% cache.nixos.org.";
    author = "ournix";
    license = "AGPL-3.0-or-later";
    tags = [ "kde" "plasma6" "dark" "stock" "cached" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    wm = "kwin";
    shell = "plasma-minimal";
    theme = "midnight-breeze";
    desktop = "kwin";
    preview = {
      summary = "Clean dark KDE Plasma 6 desktop built purely from upstream nixpkgs binary cache.";
      palette = [ "#1b1e20" "#232629" "#3daee9" "#fcfcfc" ];
      fonts = [ "Noto Sans" "JetBrainsMono Nerd Font" ];
      apps = [ "firefox" "alacritty" "konsole" "dolphin" "kate" ];
      screenshots = [ "/screenshots/midnight-plasma.svg" ];
    };
  };

  nixosModule = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      firefox
      alacritty
    ];
  };
}
