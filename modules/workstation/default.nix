{ lib, ... }:

{
  imports = [
    ./dev-tools.nix
    ./toolchains.nix
    ./services.nix
    ./recovery.nix
  ];

  options.workstation = {
    libvirt.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable libvirtd and virt-manager virtualization stack.";
    };

    services.autoStart = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether local development services (PostgreSQL, Redis/Valkey, RabbitMQ, Nginx) start automatically at boot.";
    };
  };
}
