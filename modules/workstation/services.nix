{ config, lib, pkgs, ... }:

let
  autoStart = config.workstation.services.autoStart;
in
{
  services.postgresql = {
    enable = true;
    # NixOS 26.11 defaults to PostgreSQL 18 for stateVersion >= 26.11
  };

  services.redis = {
    package = pkgs.valkey;
    servers."" = {
      enable = true;
      bind = "127.0.0.1";
    };
  };

  services.rabbitmq = {
    enable = true;
    listenAddress = "127.0.0.1";
  };

  services.nginx = {
    enable = true;
  };

  # On the live ISO, keep all service packages and unit configs available
  # without auto-starting daemons at boot.
  systemd.targets = lib.mkIf (!autoStart) {
    postgresql.wantedBy = lib.mkForce [ ];
  };
  systemd.services = lib.mkIf (!autoStart) {
    postgresql.wantedBy = lib.mkForce [ ];
    redis.wantedBy = lib.mkForce [ ];
    rabbitmq.wantedBy = lib.mkForce [ ];
    nginx.wantedBy = lib.mkForce [ ];
    libvirtd.wantedBy = lib.mkForce [ ];
  };
}
