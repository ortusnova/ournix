{
  meta = {
    kind = "wm";
    id = "kwin-arches-patched";
    name = "KWin + TaskManager (Arches Patched)";
    description = "KDE Plasma 6 Wayland with custom KWin and TaskManager patches for instant multi-column tiling and panel responsiveness.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "kde" "plasma6" "kwin" "patched" "wayland" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "homelab-cache";
    family = "kwin";
    graphical = true;
  };

  nixosModule = { ... }: {
    imports = [ ../../modules/desktop/plasma.nix ];
  };
}
