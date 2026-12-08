{
  meta = {
    kind = "module";
    id = "server-base";
    name = "Hardened Server Services";
    description = "Key-only OpenSSH, Mosh, Podman, PostgreSQL 18, fstrim, unlimited memlock, and multi-core Nix builds.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "server" "ssh" "mosh" "postgres" "podman" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ "core" ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    category = "server";
  };

  nixosModule = { ... }: {
    imports = [ ../../modules/server/services.nix ];
  };
}
