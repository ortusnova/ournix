{ self, config, lib, pkgs, ... }:

let
  cfg = config.homelab.devHost;
  smolvmPkg = self.packages.${pkgs.stdenv.hostPlatform.system}.smolvm;

  cacheSpecType = lib.types.submodule {
    options = {
      name = lib.mkOption {
        type = lib.types.str;
        description = "Short container and service name suffix (for example docker-io).";
      };
      registry = lib.mkOption {
        type = lib.types.str;
        description = "Upstream registry host (for example docker.io).";
      };
      upstream = lib.mkOption {
        type = lib.types.str;
        description = "Upstream registry HTTPS URL.";
      };
      port = lib.mkOption {
        type = lib.types.port;
        description = "Loopback host port mapped to container port 5000.";
      };
    };
  };

  sandboxRegistryCache = lib.concatMapStringsSep "," (
    c: "${c.registry}=http://${cfg.sandbox.guestGateway}:${toString c.port}"
  ) cfg.registryCaches.caches;

  sandboxEnvText = lib.concatStringsSep "\n" (
    [
      "# Managed by NixOS (modules/homelab/dev-host.nix); read by scripts/smolvm/sandbox."
      "SANDBOX_MEM_RESERVE_MIB=${toString cfg.sandbox.memReserveMib}"
      "SANDBOX_CPU_RESERVE=${toString cfg.sandbox.cpuReserve}"
      "SANDBOX_GPU_RESERVE_MIB=${toString cfg.sandbox.gpuReserveMib}"
      "SANDBOX_CPUS=${toString cfg.sandbox.cpus}"
      "SANDBOX_MEM_MIB=${toString cfg.sandbox.memMib}"
      "SANDBOX_DISK_GB=${toString cfg.sandbox.diskGb}"
      "SANDBOX_DISK_FLOOR_GB=${toString cfg.sandbox.diskFloorGb}"
      "SANDBOX_VM_KEY=${cfg.sandbox.vmKey}"
    ]
    ++ lib.optionals cfg.registryCaches.enable [
      "# Image caches as a sandbox guest reaches them (design D18)."
      "SANDBOX_REGISTRY_CACHE=${sandboxRegistryCache}"
    ]
  ) + "\n";
in
{
  options.homelab.devHost = {
    enable = lib.mkEnableOption "homelab nested-KVM sandbox host (smolvm, sandbox.env, pull-through registry caches)";

    user = lib.mkOption {
      type = lib.types.str;
      default = "brian";
      description = "Operator user owning ~/.config/homelab and user services.";
    };

    sandbox = {
      cpus = lib.mkOption { type = lib.types.int; default = 14; };
      memMib = lib.mkOption { type = lib.types.int; default = 20480; };
      diskGb = lib.mkOption { type = lib.types.int; default = 40; };
      memReserveMib = lib.mkOption { type = lib.types.int; default = 8192; };
      cpuReserve = lib.mkOption { type = lib.types.int; default = 4; };
      gpuReserveMib = lib.mkOption { type = lib.types.int; default = 0; };
      diskFloorGb = lib.mkOption { type = lib.types.int; default = 30; };
      guestGateway = lib.mkOption { type = lib.types.str; default = "100.96.0.1"; };
      vmKey = lib.mkOption {
        type = lib.types.str;
        default = "/home/${cfg.user}/.config/sops/age/homelab-vm.txt";
      };
    };

    registryCaches = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Run loopback pull-through OCI registry caches as user systemd services.";
      };

      image = lib.mkOption {
        type = lib.types.str;
        default = "ghcr.io/distribution/distribution:3.1.0@sha256:4fdc7c11dd6b58fd06e386971bf29929eebd831a074197ad1457a1aefeacf3da";
        description = "Pinned distribution registry image for pull-through caches.";
      };

      caches = lib.mkOption {
        type = lib.types.listOf cacheSpecType;
        default = [
          {
            name = "docker-io";
            registry = "docker.io";
            upstream = "https://registry-1.docker.io";
            port = 5001;
          }
          {
            name = "ghcr-io";
            registry = "ghcr.io";
            upstream = "https://ghcr.io";
            port = 5002;
          }
        ];
      };
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      smolvmPkg
      pkgs.podman
      pkgs.curl
    ];

    virtualisation.podman.enable = lib.mkDefault true;

    users.users.${cfg.user} = {
      linger = lib.mkDefault true;
      extraGroups = [ "kvm" "podman" ];
    };

    environment.etc."homelab/sandbox.env".text = sandboxEnvText;

    systemd.tmpfiles.rules =
      [
        "d /home/${cfg.user}/.config/homelab 0755 ${cfg.user} users -"
        "d /home/${cfg.user}/.local/bin 0755 ${cfg.user} users -"
        "L+ /home/${cfg.user}/.config/homelab/sandbox.env - - - - /etc/homelab/sandbox.env"
        "L+ /home/${cfg.user}/.local/bin/smolvm - - - - /run/current-system/sw/bin/smolvm"
      ]
      ++ map (
        c: "d /home/${cfg.user}/.cache/homelab-registry-cache/${c.name} 0700 ${cfg.user} users -"
      ) cfg.registryCaches.caches;

    systemd.user.services = lib.mkIf cfg.registryCaches.enable (
      lib.listToAttrs (
        map (c: {
          name = "homelab-cache-${c.name}";
          value = {
            description = "homelab sandbox image cache for ${c.registry}";
            unitConfig.ConditionUser = cfg.user;
            after = [ "network-online.target" ];
            wants = [ "network-online.target" ];
            wantedBy = [ "default.target" ];
            environment.PATH = lib.mkForce "${
              lib.makeBinPath [
                pkgs.coreutils
                pkgs.findutils
                pkgs.gnugrep
                pkgs.gnused
                pkgs.systemd
                pkgs.podman
                pkgs.slirp4netns
                pkgs.fuse-overlayfs
              ]
            }:/run/wrappers/bin:/run/current-system/sw/bin";
            serviceConfig = {
              Restart = "always";
              RestartSec = 5;
              ExecStartPre = "${pkgs.coreutils}/bin/mkdir -p %h/.cache/homelab-registry-cache/${c.name}";
              ExecStart = "${pkgs.podman}/bin/podman run --rm --replace --name homelab-cache-${c.name} -p 127.0.0.1:${toString c.port}:5000 -v %h/.cache/homelab-registry-cache/${c.name}:/var/lib/registry -e REGISTRY_PROXY_REMOTEURL=${c.upstream} -e REGISTRY_STORAGE_DELETE_ENABLED=true -e REGISTRY_PROXY_TTL=0 ${cfg.registryCaches.image}";
              ExecStop = "-${pkgs.podman}/bin/podman stop -t 10 homelab-cache-${c.name}";
            };
          };
        }) cfg.registryCaches.caches
      )
    );
  };
}
