{ config, lib, pkgs, ... }:

let
  cfg = config.hardware.thinkpadP1;

  kscreenHelpers = ''
    export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    export DBUS_SESSION_BUS_ADDRESS="''${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"
    export QT_QPA_PLATFORM=wayland

    kdoc() {
      local s f
      s=$(systemctl --user show-environment 2>/dev/null | sed -n 's/^WAYLAND_DISPLAY=//p')
      if [[ -z $s || ! -S $XDG_RUNTIME_DIR/$s ]]; then
        s=""
        for f in "$XDG_RUNTIME_DIR"/wayland-[0-9]*; do
          [[ -S $f ]] && { s=''${f##*/}; break; }
        done
      fi
      [[ -z $s ]] && return 1
      WAYLAND_DISPLAY=$s kscreen-doctor "$@"
    }

    edp_retrain() {
      local hold=''${1:-3} f
      kdoc --dpms off >/dev/null 2>&1 || return 1
      sleep "$hold"
      kdoc --dpms on >/dev/null 2>&1 || return 1
      sleep 1
      for f in /sys/class/drm/card*-eDP-*/dpms; do
        [[ -r $f && $(cat "$f") == On ]] && return 0
      done
      return 1
    }

    find_edp() {
      kdoc -o 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' \
        | awk '/^Output:/ && $3 ~ /^eDP/ {print $3; exit}'
    }
  '';

  edpRecover = pkgs.writeShellApplication {
    name = "edp-recover";
    runtimeInputs = with pkgs; [
      coreutils
      gawk
      gnugrep
      gnused
      kdePackages.libkscreen
      systemd
    ];
    text = ''
      set -u
      ${kscreenHelpers}

      OUT=$(find_edp)
      if [[ -z ''${OUT:-} ]]; then
        echo "ERROR: no eDP output found via kscreen-doctor (is a KWin session running?)" >&2
        exit 1
      fi

      echo "Retraining $OUT (all screens off for 3s)..."
      if ! edp_retrain 3; then
        echo "ERROR: DPMS off/on cycle failed" >&2
        exit 1
      fi

      if journalctl -k --since "10 seconds ago" --no-pager 2>/dev/null | grep -q 'DDI BUF A'; then
        echo "Link training failed again -- retrying once..."
        edp_retrain 5 || { echo "ERROR: DPMS off/on cycle failed" >&2; exit 1; }
      fi
      echo "Done."
    '';
  };

  edpWatchdog = pkgs.writeShellApplication {
    name = "edp-watchdog";
    runtimeInputs = with pkgs; [
      coreutils
      gawk
      gnugrep
      gnused
      kdePackages.libkscreen
      systemd
      util-linux
    ];
    text = ''
      set -u
      ${kscreenHelpers}

      TRIGGER="$XDG_RUNTIME_DIR/edp-watchdog.trigger"
      WINDOW=120
      POLL=5
      MAX_REENABLE=3

      log() { logger -t edp-watchdog "$*"; }

      edp_is_disabled() {
        kdoc -o 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' \
          | awk '/^Output:/{cur=($3 ~ /^eDP/)} cur && /^\t*disabled$/{found=1} END{exit !found}'
      }

      lid_is_open() {
        local s
        for s in /proc/acpi/button/lid/*/state; do
          [[ -r $s ]] && { grep -q open "$s" && return 0 || return 1; }
        done
        return 0
      }

      edp_connected() {
        local f
        for f in /sys/class/drm/card*-eDP-*/status; do
          [[ -r $f ]] && [[ $(cat "$f") == connected ]] && return 0
        done
        return 1
      }

      trip() {
        date +%s > "$TRIGGER"
      }

      last_retrain=0
      retrain() {
        local now out
        now=$(date +%s)
        (( now - last_retrain < 30 )) && return 0
        last_retrain=$now
        sleep 2
        out=$(find_edp)
        [[ -z $out ]] && { log "link failure seen but no eDP output found"; return 0; }
        log "link-training failure detected; retraining $out"
        if edp_retrain 3; then
          log "retrain of $out complete"
        else
          log "retrain of $out failed: DPMS off/on cycle did not complete"
        fi
        trip
      }

      supervisor() {
        local window_id="" reenables=0 t now out age
        while true; do
          sleep "$POLL"
          [[ -r $TRIGGER ]] || continue
          t=$(cat "$TRIGGER" 2>/dev/null) || continue
          [[ $t =~ ^[0-9]+$ ]] || continue
          now=$(date +%s); age=$(( now - t ))
          (( age > WINDOW )) && continue

          if [[ $t != "$window_id" ]]; then
            window_id=$t
            reenables=0
          fi

          lid_is_open || continue
          edp_connected || continue
          edp_is_disabled || continue

          (( reenables >= MAX_REENABLE )) && continue
          out=$(find_edp); [[ -z $out ]] && continue
          reenables=$(( reenables + 1 ))
          log "panel disabled ''${age}s after trigger; re-enabling $out [$reenables/$MAX_REENABLE]"
          kdoc "output.$out.enable"
          sleep 2
          if edp_is_disabled; then
            log "re-enable of $out did not stick; will retry"
          else
            log "$out re-enabled successfully"
          fi
        done
      }

      log "watchdog started (window=''${WINDOW}s, triggers: lid/resume/displaylink)"
      supervisor &
      SUPERVISOR=$!
      trap 'kill $SUPERVISOR 2>/dev/null || true' EXIT

      journalctl -f -n 0 -o cat -t kernel -t systemd-logind --no-pager | while IFS= read -r line; do
        case "$line" in
          *"Timeout waiting for DDI BUF A to get active"*) retrain ;;
          *"PSR wait timed out"*)                          retrain ;;
          *"Lid opened"*)                                  trip ;;
          *"PM: suspend exit"*)                            trip ;;
          *"Manufacturer: DisplayLink"*)                   trip ;;
          *"Initialized evdi"*)                            trip ;;
          *"Connector state: connected"*)                  trip ;;
        esac
      done
    '';
  };

  edpRecoverDesktop = pkgs.writeTextDir "share/applications/edp-recover.desktop" ''
    [Desktop Entry]
    Type=Application
    Name=Recover internal display
    Exec=${edpRecover}/bin/edp-recover
    NoDisplay=true
    StartupNotify=false
    X-KDE-GlobalAccel-CommandShortcut=true
  '';
in
{
  config = lib.mkIf (cfg.enable && cfg.edpRecovery.enable) {
    environment.systemPackages = [
      edpRecover
      edpWatchdog
      edpRecoverDesktop
    ];

    systemd.user.services.edp-watchdog = {
      description = "Auto-recover eDP panel after i915 link-training failure";
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      wantedBy = [ "graphical-session.target" ];
      unitConfig = {
        ConditionPathGlob = "/sys/class/drm/card*-eDP-*";
      };
      serviceConfig = {
        Type = "simple";
        ExecStart = "${edpWatchdog}/bin/edp-watchdog";
        Restart = "on-failure";
        RestartSec = 5;
        Nice = 10;
      };
    };
  };
}
