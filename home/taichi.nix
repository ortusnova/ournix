{ config, lib, pkgs, ... }:

let
  marketstorePgWait = pkgs.writeShellScript "marketstore-wait-postgres" ''
    for _ in $(${pkgs.coreutils}/bin/seq 60); do
      ${pkgs.postgresql_18}/bin/pg_isready -q -h 127.0.0.1 -p 5432 && exit 0
      ${pkgs.coreutils}/bin/sleep 2
    done
    echo "postgres not ready" >&2
    exit 1
  '';
in
{
  imports = [
    ./server.nix
  ];

  home.sessionVariables = {
    LINDROID_WORK = "${config.home.homeDirectory}/.local/share/lindroid/lineage-24.0";
    LINDROID_GAPPS_ZIP = "${config.home.homeDirectory}/.local/share/lindroid/gapps/MindTheGapps.zip";
  };

  systemd.user.services = {
    llama-swap-auth = {
      Unit = {
        Description = "llama-swap-auth (bearer-key reverse proxy for LAN access)";
        Documentation = [ "file://%h/dev/llms/proxy/main.go" ];
        After = [ "llama-swap.service" ];
        Wants = [ "llama-swap.service" ];
      };
      Service = {
        Type = "simple";
        Environment = [
          "LSA_LISTEN=0.0.0.0:4096"
          "LSA_UPSTREAM=http://127.0.0.1:18080"
          "LSA_KEYS_FILE=%h/.config/llama-swap/api-keys"
        ];
        ExecStart = "%h/.local/bin/llama-swap-auth";
        Restart = "on-failure";
        RestartSec = 3;
      };
      Install = {
        WantedBy = [ "default.target" ];
      };
    };

    marketstore = {
      Unit = {
        Description = "MarketStore time-series database server";
        After = [ "network.target" ];
      };
      Service = {
        Type = "simple";
        Environment = [
          "GOPATH=%h/worktrees/marketstore/prod/build"
        ];
        WorkingDirectory = "%h/.local/share/marketstore";
        ExecStartPre = "${marketstorePgWait}";
        ExecStart = "%h/worktrees/marketstore/prod/marketstore start --config %h/.local/share/marketstore/mkts.yml";
        TimeoutStartSec = 180;
        Restart = "on-failure";
        RestartSec = 5;
      };
      Install = {
        WantedBy = [ "default.target" ];
      };
    };

    "mkts-dailycheck@" = {
      Unit = {
        Description = "Verify trigger-built 1D bars against regular-session 1Min bars (%i)";
      };
      Service = {
        Type = "oneshot";
        ExecStart = "${pkgs.bash}/bin/sh -c 'd=$(TZ=America/New_York ${pkgs.coreutils}/bin/date +%%F); o=%h/.local/share/marketstore-growth/profiles/dailycheck-$d-%i.txt; %h/.local/share/marketstore-growth/dailycheck -day $d > \"$o\" 2>&1; echo \"exit=$?\" >> \"$o\"'";
      };
    };

    "mkts-profile@" = {
      Unit = {
        Description = "MarketStore perf CPU profile (%i)";
      };
      Service = {
        Type = "oneshot";
        Environment = [
          "PATH=${
            lib.makeBinPath [
              pkgs.bash
              pkgs.coreutils
              pkgs.gawk
              pkgs.gnugrep
              pkgs.gnused
              pkgs.procps
              pkgs.linuxPackages_7_3.perf
            ]
          }:/run/current-system/sw/bin"
        ];
        ExecStart = "%h/.local/share/marketstore-growth/profile.sh %i 180";
        Nice = 10;
      };
    };
  };

  systemd.user.timers = {
    "mkts-dailycheck@noon" = {
      Unit = {
        Description = "Informational intraday 1D-vs-1Min check";
      };
      Timer = {
        OnCalendar = "Mon..Fri 12:00:30 America/New_York";
        AccuracySec = "1s";
        Unit = "mkts-dailycheck@noon.service";
      };
      Install = {
        WantedBy = [ "timers.target" ];
      };
    };

    "mkts-dailycheck@postclose" = {
      Unit = {
        Description = "Deterministic post-close 1D-vs-1Min check";
      };
      Timer = {
        OnCalendar = "Mon..Fri 16:05:00 America/New_York";
        AccuracySec = "1s";
        Unit = "mkts-dailycheck@postclose.service";
      };
      Install = {
        WantedBy = [ "timers.target" ];
      };
    };

    "mkts-profile@open" = {
      Unit = {
        Description = "Profile marketstore across the 09:30 ET open";
      };
      Timer = {
        OnCalendar = "Mon..Fri 09:29:30 America/New_York";
        AccuracySec = "1s";
        Unit = "mkts-profile@open.service";
      };
      Install = {
        WantedBy = [ "timers.target" ];
      };
    };

    "mkts-profile@close" = {
      Unit = {
        Description = "Profile marketstore across the 16:00 ET close";
      };
      Timer = {
        OnCalendar = "Mon..Fri 15:58:30 America/New_York";
        AccuracySec = "1s";
        Unit = "mkts-profile@close.service";
      };
      Install = {
        WantedBy = [ "timers.target" ];
      };
    };
  };
}
