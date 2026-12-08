{
  meta = {
    kind = "module";
    id = "dev-services";
    name = "Local Development Data Services";
    description = "PostgreSQL 18, Valkey (Redis), RabbitMQ, and Nginx configured for local development (toggleable autoStart).";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "postgres" "redis" "valkey" "rabbitmq" "nginx" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ "core" ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    category = "dev";
  };

  nixosModule = { ... }: {
    imports = [ ../../modules/workstation/services.nix ];
  };
}
