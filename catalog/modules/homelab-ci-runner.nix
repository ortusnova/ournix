{
  meta = {
    kind = "module";
    id = "homelab-ci-runner";
    name = "Homelab Ephemeral CI Runner";
    description = "On-demand ephemeral Actions runners inside smolvm microVMs with egress filtering.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "homelab" "ci" "smolvm" ];
    platforms = [ "x86_64-linux" ];
    requires = [ "core" "homelab-dev-host" ];
    conflicts = [ ];
    cachePolicy = "homelab-cache";
    category = "homelab";
  };

  nixosModule = { lib, ... }: {
    imports = [ ../../modules/homelab/ci-runner.nix ];
    homelab.ciRunner.enable = lib.mkDefault true;
  };
}
