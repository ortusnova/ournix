{ self, homelab, config, lib, pkgs, ... }:

let
  cfg = config.homelab.ciRunner;
  smolvmPkg = self.packages.${pkgs.stdenv.hostPlatform.system}.smolvm;
  pyYaml = pkgs.python3.withPackages (ps: [ ps.pyyaml ]);

  runnerInputs = pkgs.runCommand "homelab-ci-runner-inputs" {
    nativeBuildInputs = [ pyYaml ];
  } ''
    mkdir -p "$out"
    install -m 0644 ${homelab}/homelab/taichi_ci_runner.py "$out/taichi_ci_runner.py"
    install -m 0644 ${homelab}/lib/taichi-ci-runner/Containerfile "$out/Containerfile"
    install -m 0755 ${homelab}/lib/taichi-ci-runner/start.sh "$out/start.sh"
    python3 -c 'import json, pathlib, sys, yaml; pathlib.Path(sys.argv[2]).write_text(json.dumps(yaml.safe_load(pathlib.Path(sys.argv[1]).read_text()), indent=2) + "\n")' \
      ${homelab}/lib/taichi-ci-runner/egress-hosts.yaml \
      "$out/egress-hosts.json"
  '';

  ciRunnerEnvText = lib.concatStringsSep "\n" [
    "# Managed by NixOS (modules/homelab/ci-runner.nix); read by homelab-ci-runner.service."
    "CI_RUNNER_REPO=${cfg.repo}"
    "CI_RUNNER_LABEL=${cfg.label}"
    "CI_RUNNER_CPUS=${toString cfg.cpus}"
    "CI_RUNNER_MEM_MIB=${toString cfg.memMib}"
    "CI_RUNNER_DISK_GB=${toString cfg.diskGb}"
    "CI_RUNNER_TIMEOUT_S=${toString cfg.timeoutS}"
    "CI_RUNNER_TOKEN_FILE=${cfg.tokenFile}"
    "CI_RUNNER_INPUTS=${runnerInputs}"
    "CI_RUNNER_SMOLVM=${smolvmPkg}/bin/smolvm"
    "CI_RUNNER_PODMAN=${pkgs.podman}/bin/podman"
    "CI_RUNNER_SANDBOX_ENV=/etc/homelab/sandbox.env"
  ] + "\n";
in
{
  options.homelab.ciRunner = {
    enable = lib.mkEnableOption "on-demand ephemeral GitHub Actions runners in smolvm microVMs";

    user = lib.mkOption {
      type = lib.types.str;
      default = "brian";
      description = "User running the homelab-ci-runner systemd user service.";
    };

    repo = lib.mkOption {
      type = lib.types.str;
      default = "ortusnova/homelab";
    };

    label = lib.mkOption {
      type = lib.types.str;
      default = "taichi-ephemeral";
    };

    cpus = lib.mkOption { type = lib.types.int; default = 4; };
    memMib = lib.mkOption { type = lib.types.int; default = 6144; };
    diskGb = lib.mkOption { type = lib.types.int; default = 20; };
    timeoutS = lib.mkOption { type = lib.types.int; default = 5400; };

    tokenFile = lib.mkOption {
      type = lib.types.str;
      default = "/home/${cfg.user}/.config/homelab/ci-runner-token";
      description = "Operator-provisioned 0600 GitHub PAT file (never stored in /nix/store).";
    };
  };

  config = lib.mkIf cfg.enable {
    homelab.devHost.enable = lib.mkDefault true;
    homelab.devHost.user = lib.mkDefault cfg.user;

    environment.etc."homelab/ci-runner.env".text = ciRunnerEnvText;

    systemd.tmpfiles.rules = [
      "L+ /home/${cfg.user}/.config/homelab/ci-runner.env - - - - /etc/homelab/ci-runner.env"
    ];

    systemd.user.services.homelab-ci-runner = {
      description = "homelab: on-demand GitHub runners for ${cfg.repo}, one smolvm machine per queued job";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      wantedBy = [ "default.target" ];
      unitConfig = {
        ConditionUser = cfg.user;
        ConditionPathExists = cfg.tokenFile;
      };
      environment.PATH = lib.mkForce "${
        lib.makeBinPath [
          pkgs.coreutils
          pkgs.findutils
          pkgs.gnugrep
          pkgs.gnused
          pkgs.systemd
          pkgs.bash
          pkgs.podman
          pkgs.slirp4netns
          pkgs.fuse-overlayfs
          pkgs.e2fsprogs
          pkgs.zstd
          pkgs.gnutar
          pkgs.gzip
          smolvmPkg
        ]
      }:/run/wrappers/bin:/run/current-system/sw/bin";
      serviceConfig = {
        Type = "simple";
        EnvironmentFile = "/etc/homelab/ci-runner.env";
        ExecStartPre = "${pkgs.python3}/bin/python3 ${runnerInputs}/taichi_ci_runner.py image";
        ExecStart = "${pkgs.python3}/bin/python3 ${runnerInputs}/taichi_ci_runner.py serve";
        ExecStopPost = "-${pkgs.python3}/bin/python3 ${runnerInputs}/taichi_ci_runner.py drain";
        KillMode = "process";
        TimeoutStartSec = 900;
        TimeoutStopSec = 300;
        Restart = "on-failure";
        RestartSec = 30;
        Nice = 10;
        IOSchedulingClass = "best-effort";
        IOSchedulingPriority = 7;
      };
    };
  };
}
