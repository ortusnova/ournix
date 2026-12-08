{
  meta = {
    kind = "module";
    id = "homelab-dev-host";
    name = "Homelab MicroVM Dev Host (smolvm)";
    description = "Enables smolvm sandbox host environment, OCI registry pull-through caches, and LAN dev host configuration.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "homelab" "smolvm" "microvm" ];
    platforms = [ "x86_64-linux" ];
    requires = [ "core" ];
    conflicts = [ ];
    cachePolicy = "homelab-cache";
    category = "homelab";
  };

  nixosModule = { lib, ... }: {
    imports = [ ../../modules/homelab/dev-host.nix ];
    homelab.devHost.enable = lib.mkDefault true;
  };
}
