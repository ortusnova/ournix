{ config, lib, pkgs, homelab, ... }:

let
  cfg = config.homelab.fleetBackup;
  pyYaml = pkgs.python3.withPackages (ps: [ ps.pyyaml ]);
  seedCaFlag = lib.optionalString (cfg.seedCaFile != null)
    " --seed-ca ${lib.escapeShellArg cfg.seedCaFile}";
in
{
  options.homelab.fleetBackup = {
    enable = lib.mkEnableOption "periodic replication of the seed Forgejo repositories to GitHub";

    user = lib.mkOption {
      type = lib.types.str;
      default = "brian";
      description = "Local user whose systemd user timer runs fleet replication.";
    };

    env = lib.mkOption {
      type = lib.types.enum [ "metal" "vm" ];
      default = "metal";
      description = "Homelab environment to replicate.";
    };

    seedUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://git.pellr.com";
      description = "HTTPS origin of the seed Forgejo instance.";
    };

    seedCaFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Optional path to the seed root CA PEM file; null uses system CA roots.";
    };

    seedTokenFile = lib.mkOption {
      type = lib.types.str;
      default = "/home/${cfg.user}/.config/homelab/fleet-backup-seed-token";
      description = "Mode-0600 file containing the read-only flux-reader Forgejo token.";
    };

    githubTokenFile = lib.mkOption {
      type = lib.types.str;
      default = "/home/${cfg.user}/.config/homelab/fleet-backup-github-token";
      description = "Mode-0600 file containing the GitHub replication token.";
    };

    onCalendar = lib.mkOption {
      type = lib.types.str;
      default = "*:0/15";
      description = "Systemd timer OnCalendar schedule.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.user.services.homelab-fleet-backup = {
      description = "Replicate homelab seed Forgejo repositories (${cfg.env}) to GitHub";
      unitConfig = {
        ConditionUser = cfg.user;
        ConditionPathExists = [
          cfg.seedTokenFile
          cfg.githubTokenFile
        ];
      };
      serviceConfig = {
        Type = "oneshot";
        WorkingDirectory = "${homelab}";
        Environment = [
          "PYTHONPATH=${homelab}"
          "PATH=${lib.makeBinPath [ pyYaml pkgs.git pkgs.gh pkgs.coreutils ]}"
          "SSL_CERT_FILE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt"
        ];
        ExecStart = "${pyYaml}/bin/python3 -m homelab.fleet_backup --env ${lib.escapeShellArg cfg.env} --root ${homelab} --seed-url ${lib.escapeShellArg cfg.seedUrl} --seed-token-file ${lib.escapeShellArg cfg.seedTokenFile} --github-token-file ${lib.escapeShellArg cfg.githubTokenFile}${seedCaFlag}";
      };
    };

    systemd.user.timers.homelab-fleet-backup = {
      description = "Periodic replication of homelab seed Forgejo repositories to GitHub";
      wantedBy = [ "timers.target" ];
      unitConfig = {
        ConditionUser = cfg.user;
        ConditionPathExists = [
          cfg.seedTokenFile
          cfg.githubTokenFile
        ];
      };
      timerConfig = {
        OnCalendar = cfg.onCalendar;
        RandomizedDelaySec = "2m";
        Persistent = true;
      };
    };
  };
}
