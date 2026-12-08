{
  meta = {
    kind = "module";
    id = "homelab-fleet-backup";
    name = "Homelab Fleet Git Replication Timer";
    description = "Periodic systemd timer replicating seed Forgejo repositories to remote mirror.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "homelab" "backup" "forgejo" ];
    platforms = [ "x86_64-linux" ];
    requires = [ "core" ];
    conflicts = [ ];
    cachePolicy = "homelab-cache";
    category = "homelab";
  };

  nixosModule = { lib, ... }: {
    imports = [ ../../modules/homelab/fleet-backup.nix ];
    homelab.fleetBackup.enable = lib.mkDefault true;
  };
}
