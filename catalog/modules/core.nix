{
  meta = {
    kind = "module";
    id = "core";
    name = "Ournix Core Foundation";
    description = "Nix flakes, ZRAM swap, NetworkManager, mDNS (Avahi), systemd-resolved, firewall, fwupd, pcscd, and Zsh default shell.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "core" "networking" "zsh" "base" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    category = "core";
  };

  nixosModule = { ... }: {
    imports = [ ../../modules/core ];
  };
}
