{
  meta = {
    kind = "module";
    id = "containers";
    name = "Rootless Podman Containers";
    description = "Podman container runtime with DNS-enabled default networking and podman-compose.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "podman" "containers" "oci" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ "core" ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    category = "networking";
  };

  nixosModule = { lib, pkgs, ... }: {
    virtualisation.podman = {
      enable = lib.mkDefault true;
      dockerCompat = lib.mkDefault false;
      defaultNetwork.settings.dns_enabled = lib.mkDefault true;
    };
    environment.systemPackages = [ pkgs.podman-compose ];
  };
}
