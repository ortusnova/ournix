{
  meta = {
    kind = "wm";
    id = "none";
    name = "Headless / None";
    description = "No graphical display manager or Wayland/X11 compositor; optimized for SSH, servers, and terminal-only hosts.";
    author = "ournix";
    license = "AGPL-3.0-or-later";
    tags = [ "headless" "server" "tty" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    family = "none";
    graphical = false;
  };

  nixosModule = { ... }: { };
}
