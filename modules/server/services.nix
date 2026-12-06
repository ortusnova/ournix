{ config, lib, pkgs, ... }:

{
  options.server.services = {
    autoStart = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether server daemons (such as PostgreSQL) start automatically at boot.";
    };
  };

  config = {
    services.openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "prohibit-password";
      };
    };

    programs.mosh.enable = true;

    networking.firewall = {
      allowedTCPPorts = [
        4096
        5993
        5995
        5996
      ];
      allowedUDPPortRanges = [
        {
          from = 60000;
          to = 61000;
        }
      ];
    };

    virtualisation.podman = {
      enable = true;
      dockerCompat = false;
      defaultNetwork.settings.dns_enabled = true;
    };

    services.postgresql = {
      enable = true;
      package = pkgs.postgresql_18;
      enableTCPIP = true;
      authentication = lib.mkOverride 10 ''
        local all all trust
        host  all all 127.0.0.1/32 md5
        host  all all ::1/128      md5
      '';
    };

    systemd.services.postgresql.wantedBy = lib.mkIf (!config.server.services.autoStart) (lib.mkForce [ ]);
    systemd.targets.postgresql.wantedBy = lib.mkIf (!config.server.services.autoStart) (lib.mkForce [ ]);

    services.fstrim.enable = true;

    security.pam.loginLimits = [
      {
        domain = "@wheel";
        item = "memlock";
        type = "-";
        value = "unlimited";
      }
    ];

    nix.settings = {
      max-jobs = "auto";
      cores = 0;
    };
  };
}
