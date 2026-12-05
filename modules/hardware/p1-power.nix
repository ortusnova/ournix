{ config, lib, pkgs, ... }:

let
  cfg = config.hardware.thinkpadP1;

  setChargeThresholds = pkgs.writeShellApplication {
    name = "set-charge-thresholds";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      if [[ $# -ne 2 ]]; then
        echo "Usage: set-charge-thresholds <start> <stop>" >&2
        exit 1
      fi

      START="$1"
      STOP="$2"

      if ! [[ "$START" =~ ^[0-9]+$ ]] || ! [[ "$STOP" =~ ^[0-9]+$ ]]; then
        echo "Error: both arguments must be integers" >&2
        exit 1
      fi

      if [[ "$START" -lt 0 || "$START" -gt 100 || "$STOP" -lt 0 || "$STOP" -gt 100 ]]; then
        echo "Error: values must be between 0 and 100" >&2
        exit 1
      fi

      if [[ "$START" -ge "$STOP" ]]; then
        echo "Error: start ($START) must be less than stop ($STOP)" >&2
        exit 1
      fi

      SYSFS_START="/sys/class/power_supply/BAT0/charge_start_threshold"
      SYSFS_STOP="/sys/class/power_supply/BAT0/charge_stop_threshold"

      if [[ ! -w "$SYSFS_STOP" ]] || [[ ! -w "$SYSFS_START" ]]; then
        echo "Error: cannot write to charge threshold sysfs files (not root?)" >&2
        exit 1
      fi

      echo "$STOP" > "$SYSFS_STOP"
      echo "$START" > "$SYSFS_START"
    '';
  };

  powerCli = pkgs.writeShellApplication {
    name = "power";
    runtimeInputs = with pkgs; [
      coreutils
      curl
      gawk
      gnugrep
      gnused
      libnotify
      lsof
      procps
      systemd
      tuned
    ];
    text = ''
      NVIDIA_PCI="0000:01:00.0"
      GPU_POWER_STATUS="/sys/bus/pci/devices/''${NVIDIA_PCI}/power/runtime_status"
      GPU_POWER_CONTROL="/sys/bus/pci/devices/''${NVIDIA_PCI}/power/control"

      BAT_CAPACITY="/sys/class/power_supply/BAT0/capacity"
      BAT_STATUS="/sys/class/power_supply/BAT0/status"
      BAT_START_THRESH="/sys/class/power_supply/BAT0/charge_start_threshold"
      BAT_STOP_THRESH="/sys/class/power_supply/BAT0/charge_stop_threshold"
      BAT_ENERGY_FULL="/sys/class/power_supply/BAT0/energy_full"
      BAT_ENERGY_FULL_DESIGN="/sys/class/power_supply/BAT0/energy_full_design"
      BAT_ENERGY_NOW="/sys/class/power_supply/BAT0/energy_now"
      BAT_POWER_NOW="/sys/class/power_supply/BAT0/power_now"

      CHARGE_MONITOR_PID="/tmp/power-charge-monitor.pid"
      THRESHOLD_HELPER="${setChargeThresholds}/bin/set-charge-thresholds"

      CONSERVE_START=75
      CONSERVE_STOP=80
      FULL_START=95
      FULL_STOP=100

      RED='\033[0;31m'
      GREEN='\033[0;32m'
      YELLOW='\033[0;33m'
      CYAN='\033[0;36m'
      BOLD='\033[1m'
      DIM='\033[2m'
      RESET='\033[0m'

      read_sysfs() {
        if [[ -r "$1" ]]; then
          cat "$1" 2>/dev/null || echo "N/A"
        else
          echo "N/A"
        fi
      }

      gpu_runtime_status() {
        read_sysfs "$GPU_POWER_STATUS"
      }

      gpu_power_draw() {
        if command -v nvidia-smi >/dev/null 2>&1; then
          nvidia-smi --query-gpu=power.draw --format=csv,noheader,nounits 2>/dev/null || echo "N/A"
        else
          echo "N/A"
        fi
      }

      gpu_vram_usage() {
        if command -v nvidia-smi >/dev/null 2>&1; then
          nvidia-smi --query-gpu=memory.used,memory.total --format=csv,noheader 2>/dev/null || echo "N/A"
        else
          echo "N/A"
        fi
      }

      gpu_processes() {
        if command -v nvidia-smi >/dev/null 2>&1; then
          nvidia-smi --query-compute-apps=pid,process_name,used_memory --format=csv,noheader 2>/dev/null || true
        fi
      }

      print_gpu_status() {
        local gpu_status
        gpu_status=$(gpu_runtime_status)

        echo -e "''${BOLD}GPU''${RESET}"
        echo "──────────────────────────────────"

        case "$gpu_status" in
          suspended)
            echo -e "  State:     ''${GREEN}suspended (D3 ~0W)''${RESET}"
            ;;
          active)
            local power vram
            power=$(gpu_power_draw)
            vram=$(gpu_vram_usage)
            echo -e "  State:     ''${YELLOW}active''${RESET} — ''${power}W, VRAM ''${vram}"
            ;;
          *)
            echo -e "  State:     ''${RED}''${gpu_status}''${RESET}"
            ;;
        esac

        if [[ -r "$GPU_POWER_CONTROL" ]]; then
          local ctrl
          ctrl=$(cat "$GPU_POWER_CONTROL")
          if [[ "$ctrl" != "auto" ]]; then
            echo -e "  RTD3:      ''${RED}BLOCKED''${RESET} — power/control=''${ctrl} (should be 'auto')"
          else
            echo -e "  RTD3:      ''${GREEN}enabled''${RESET}"
          fi
        fi

        if systemctl is-active --quiet ollama.service 2>/dev/null; then
          echo -e "  Ollama:    ''${GREEN}running''${RESET}"
        else
          echo -e "  Ollama:    stopped"
        fi

        if [[ "$gpu_status" == "active" ]]; then
          local procs
          procs=$(gpu_processes)
          if [[ -n "$procs" ]]; then
            echo ""
            echo "  GPU compute processes:"
            while IFS= read -r line; do
              echo "    $line"
            done <<< "$procs"
          fi

          if ! systemctl is-active --quiet ollama.service 2>/dev/null; then
            local holders
            holders=$(lsof /dev/nvidia* 2>/dev/null | tail -n +2 | awk '{print $1}' | sort -u || true)
            if [[ -n "$holders" ]]; then
              echo ""
              echo -e "  ''${YELLOW}Warning:''${RESET} GPU active but ollama stopped."
              echo "  Processes holding /dev/nvidia*: $holders"
            fi
          fi
        fi
      }

      gpu_on() {
        echo -e "''${CYAN}Starting Ollama...''${RESET}"
        sudo systemctl start ollama.service

        local i=0
        while [[ $i -lt 20 ]]; do
          if curl -sf http://localhost:11434/api/tags >/dev/null 2>&1; then
            echo -e "''${GREEN}Ollama is ready.''${RESET}"
            break
          fi
          sleep 0.5
          i=$((i + 1))
        done
        if [[ $i -eq 20 ]]; then
          echo -e "''${YELLOW}Ollama started but API not responding yet.''${RESET}"
        fi

        echo ""
        print_gpu_status
      }

      gpu_off() {
        echo -e "''${CYAN}Stopping Ollama...''${RESET}"
        sudo systemctl stop ollama.service
        sleep 2

        local gpu_status
        gpu_status=$(gpu_runtime_status)
        if [[ "$gpu_status" == "suspended" ]]; then
          echo -e "''${GREEN}GPU has entered D3 suspend.''${RESET}"
        else
          echo -e "''${YELLOW}GPU status: ''${gpu_status}''${RESET}"
        fi

        echo ""
        print_gpu_status
      }

      battery_health_pct() {
        local full design
        full=$(read_sysfs "$BAT_ENERGY_FULL")
        design=$(read_sysfs "$BAT_ENERGY_FULL_DESIGN")
        if [[ "$full" != "N/A" && "$design" != "N/A" && "$design" -gt 0 ]]; then
          echo $(( full * 100 / design ))
        else
          echo "N/A"
        fi
      }

      battery_power_w() {
        local power_uw
        power_uw=$(read_sysfs "$BAT_POWER_NOW")
        if [[ "$power_uw" =~ ^[0-9]+$ && "$power_uw" -gt 0 ]]; then
          printf '%d.%d' $(( power_uw / 1000000 )) $(( (power_uw % 1000000) / 100000 ))
        else
          echo "N/A"
        fi
      }

      time_to_full() {
        local stop="$1"
        local energy_now energy_full power_uw

        energy_now=$(read_sysfs "$BAT_ENERGY_NOW")
        energy_full=$(read_sysfs "$BAT_ENERGY_FULL")
        power_uw=$(read_sysfs "$BAT_POWER_NOW")

        [[ "$energy_now" =~ ^[0-9]+$ ]] || { echo "N/A"; return; }
        [[ "$energy_full" =~ ^[0-9]+$ ]] || { echo "N/A"; return; }
        [[ "$power_uw" =~ ^[0-9]+$ && "$power_uw" -gt 0 ]] || { echo "N/A"; return; }

        local target_energy
        if [[ "$stop" =~ ^[0-9]+$ && "$stop" -gt 0 && "$stop" -lt 100 ]]; then
          target_energy=$(( energy_full * stop / 100 ))
        else
          target_energy="$energy_full"
        fi

        local delta=$(( target_energy - energy_now ))
        if [[ "$delta" -le 0 ]]; then
          echo "at target"
          return
        fi

        local total_min=$(( delta * 60 / power_uw ))
        local hours=$(( total_min / 60 ))
        local mins=$(( total_min % 60 ))

        if [[ "$hours" -gt 0 ]]; then
          printf '%dh %02dm' "$hours" "$mins"
        else
          printf '%dm' "$mins"
        fi
      }

      print_charge_status() {
        local capacity status start stop health
        capacity=$(read_sysfs "$BAT_CAPACITY")
        status=$(read_sysfs "$BAT_STATUS")
        start=$(read_sysfs "$BAT_START_THRESH")
        stop=$(read_sysfs "$BAT_STOP_THRESH")
        health=$(battery_health_pct)

        echo -e "''${BOLD}Battery''${RESET}"
        echo "──────────────────────────────────"
        echo -e "  Charge:    ''${capacity}% (''${status})"
        echo -e "  Health:    ''${health}%"

        local power_w
        power_w=$(battery_power_w)
        if [[ "$power_w" != "N/A" ]]; then
          case "$status" in
            Charging)
              echo -e "  Charging:  ''${GREEN}''${power_w} W''${RESET}"
              local eta
              eta=$(time_to_full "$stop")
              if [[ "$eta" != "N/A" ]]; then
                echo -e "  Time full: ''${eta}"
              fi
              ;;
            Discharging)
              echo -e "  Draining:  ''${YELLOW}''${power_w} W''${RESET}"
              ;;
          esac
        fi

        if [[ "$stop" =~ ^[0-9]+$ ]] && [[ "$stop" -ge 100 ]]; then
          echo -e "  Thresholds: start=''${start}, stop=''${stop} ''${YELLOW}(charging to full)''${RESET}"
        else
          echo -e "  Thresholds: start=''${start}, stop=''${stop} (conserve mode)"
        fi

        if [[ -f "$CHARGE_MONITOR_PID" ]]; then
          local pid
          pid=$(cat "$CHARGE_MONITOR_PID")
          if kill -0 "$pid" 2>/dev/null; then
            echo -e "  Monitor:   ''${CYAN}running''${RESET} (PID ''${pid}) — will restore ''${CONSERVE_START}/''${CONSERVE_STOP} at 100%"
          else
            echo -e "  Monitor:   stale PID file (cleaning up)"
            rm -f "$CHARGE_MONITOR_PID"
          fi
        fi
      }

      set_thresholds() {
        local start="$1" stop="$2"
        echo -e "  ''${DIM}sudo ''${THRESHOLD_HELPER} ''${start} ''${stop}''${RESET}"
        sudo "$THRESHOLD_HELPER" "$start" "$stop"
      }

      kill_monitor() {
        if [[ -f "$CHARGE_MONITOR_PID" ]]; then
          local pid
          pid=$(cat "$CHARGE_MONITOR_PID")
          if kill -0 "$pid" 2>/dev/null; then
            kill "$pid" 2>/dev/null || true
          fi
          rm -f "$CHARGE_MONITOR_PID"
        fi
      }

      charge_full() {
        kill_monitor

        local capacity current_stop
        capacity=$(read_sysfs "$BAT_CAPACITY")
        current_stop=$(read_sysfs "$BAT_STOP_THRESH")

        if [[ "$current_stop" =~ ^[0-9]+$ ]] && [[ "$current_stop" -ge 100 ]]; then
          echo "Already set to charge to full (stop=''${current_stop})."
          echo ""
          print_charge_status
          return 0
        fi

        echo "Setting charge thresholds for full charge:"
        set_thresholds "$FULL_START" "$FULL_STOP"
        echo ""

        if [[ "$capacity" =~ ^[0-9]+$ ]] && [[ "$capacity" -ge 100 ]]; then
          echo -e "''${GREEN}Battery is already at 100%.''${RESET} Restoring conserve thresholds."
          set_thresholds "$CONSERVE_START" "$CONSERVE_STOP"
          echo ""
          print_charge_status
          return 0
        fi

        echo "Battery at ''${capacity}%. Charging to 100%."
        echo "Monitoring in background — thresholds will auto-restore to ''${CONSERVE_START}/''${CONSERVE_STOP} when full."

        nohup "''${BASH_SOURCE[0]}" _charge-monitor >/dev/null 2>&1 &

        echo ""
        print_charge_status
      }

      charge_monitor_daemon() {
        echo "$$" > "$CHARGE_MONITOR_PID"
        while true; do
          sleep 30
          local capacity
          capacity=$(cat "$BAT_CAPACITY" 2>/dev/null || echo 0)
          if [[ "$capacity" -ge 100 ]]; then
            sudo "$THRESHOLD_HELPER" "$CONSERVE_START" "$CONSERVE_STOP"
            if [[ -n "''${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
              notify-send -i battery-full \
                "Battery Fully Charged" \
                "Charge limit restored to ''${CONSERVE_STOP}%." 2>/dev/null || true
            fi
            rm -f "$CHARGE_MONITOR_PID"
            exit 0
          fi
        done
      }

      charge_conserve() {
        kill_monitor
        echo "Restoring charge thresholds to conserve mode:"
        set_thresholds "$CONSERVE_START" "$CONSERVE_STOP"
        echo ""
        print_charge_status
      }

      print_profile_status() {
        echo -e "''${BOLD}Power Profile''${RESET}"
        echo "──────────────────────────────────"

        local profile
        profile=$(tuned-adm active 2>/dev/null | sed 's/Current active profile: //' || echo "N/A")
        echo -e "  Active:    ''${profile}"

        local governor epp turbo platform
        governor=$(read_sysfs /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor)
        epp=$(read_sysfs /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference)
        turbo=$(read_sysfs /sys/devices/system/cpu/intel_pstate/no_turbo)
        platform=$(read_sysfs /sys/firmware/acpi/platform_profile)

        if [[ "$turbo" == "0" ]]; then
          turbo="on"
        elif [[ "$turbo" == "1" ]]; then
          turbo="off"
        fi

        echo -e "  Governor:  ''${governor}"
        echo -e "  EPP:       ''${epp}"
        echo -e "  Turbo:     ''${turbo}"
        echo -e "  Platform:  ''${platform}"
      }

      print_full_status() {
        print_profile_status
        echo ""
        print_charge_status
        echo ""
        print_gpu_status
      }

      case "''${1:-}" in
        status)
          print_full_status
          ;;
        gpu)
          case "''${2:-}" in
            on)     gpu_on ;;
            off)    gpu_off ;;
            status) print_gpu_status ;;
            *)      echo "Usage: power gpu {on|off|status}"; exit 1 ;;
          esac
          ;;
        charge)
          case "''${2:-}" in
            full)     charge_full ;;
            conserve) charge_conserve ;;
            status)   print_charge_status ;;
            *)        echo "Usage: power charge {full|conserve|status}"; exit 1 ;;
          esac
          ;;
        _charge-monitor)
          charge_monitor_daemon
          ;;
        *)
          echo "Usage: power {status|gpu|charge}"
          echo ""
          echo "  power status              Full system power overview"
          echo "  power gpu on|off|status   Manage NVIDIA GPU + Ollama"
          echo "  power charge full         Charge to 100%, auto-restore when done"
          echo "  power charge conserve     Restore charge thresholds to 75/80%"
          echo "  power charge status       Show battery and threshold info"
          exit 1
          ;;
      esac
    '';
  };

  p1PowersaveScript = pkgs.writeShellScript "p1-powersave-script.sh" ''
    . ${pkgs.tuned}/lib/tuned/functions

    start() {
        enable_usb_autosuspend
        enable_wifi_powersave
        return 0
    }

    stop() {
        disable_usb_autosuspend
        disable_wifi_powersave
        return 0
    }

    process "$@"
  '';
in
{
  config = lib.mkIf (cfg.enable && cfg.power.enable) {
    services.thermald.enable = true;

    services.power-profiles-daemon.enable = lib.mkForce false;

    services.tuned = {
      enable = true;
      ppdSupport = true;

      ppdSettings = {
        main = {
          default = "balanced";
          battery_detection = true;
        };
        profiles = {
          power-saver = "p1-powersave";
          balanced = "p1-balanced";
          performance = "p1-performance";
        };
        battery = {
          balanced = "p1-balanced";
        };
      };

      profiles = {
        p1-powersave = {
          main.summary = "ThinkPad P1 Gen 7 — maximum battery life";
          cpu = {
            governor = "powersave";
            energy_perf_bias = "power";
            energy_performance_preference = "power";
            no_turbo = 1;
          };
          acpi.platform_profile = "low-power";
          audio.timeout = 10;
          video.panel_power_savings = 3;
          scsi_host.alpm = "med_power_with_dipm";
          sysctl = {
            "vm.laptop_mode" = 5;
            "vm.dirty_writeback_centisecs" = 1500;
            "kernel.nmi_watchdog" = 0;
          };
          script.script = "\${i:PROFILE_DIR}/script.sh";
        };

        p1-performance = {
          main.summary = "ThinkPad P1 Gen 7 — AC maximum responsiveness (performance EPP, balanced power envelope)";
          cpu = {
            governor = "powersave";
            energy_perf_bias = "performance";
            energy_performance_preference = "performance";
            no_turbo = 0;
          };
          acpi.platform_profile = "balanced";
          audio.timeout = 0;
          video.panel_power_savings = 0;
          disk.readahead = ">4096";
          scsi_host.alpm = "max_performance";
          sysctl = {
            "vm.swappiness" = 10;
            "kernel.sched_autogroup_enabled" = 1;
            "kernel.nmi_watchdog" = 0;
          };
        };

        p1-balanced = {
          main = {
            summary = "ThinkPad P1 Gen 7 — AC middle tier (balanced EPP, balanced power envelope)";
            include = "p1-performance";
          };
          cpu = {
            governor = "powersave";
            energy_perf_bias = "normal";
            energy_performance_preference = "balance_performance";
            no_turbo = 0;
          };
        };
      };
    };

    environment.etc."tuned/profiles/p1-powersave/script.sh" = {
      source = p1PowersaveScript;
      mode = "0755";
    };

    # Custom fan curve matching /etc/thinkfan.yaml on P1 Gen 7
    services.thinkfan = {
      enable = true;
      settings = {
        sensors = [
          {
            hwmon = "/sys/class/hwmon";
            name = "thinkpad";
            indices = [ 1 ];
          }
          {
            hwmon = "/sys/class/hwmon";
            name = "coretemp";
            indices = [ 1 ];
          }
          {
            tpacpi = "/proc/acpi/ibm/thermal";
            indices = [ 1 ];
            optional = true;
          }
        ];
        fans = [
          {
            tpacpi = "/proc/acpi/ibm/fan";
          }
        ];
        levels = [
          {
            speed = 1;
            upper_limit = [ 64 98 65 ];
          }
          {
            speed = 2;
            lower_limit = [ 60 94 60 ];
            upper_limit = [ 68 100 70 ];
          }
          {
            speed = 3;
            lower_limit = [ 65 96 65 ];
            upper_limit = [ 72 102 75 ];
          }
          {
            speed = 4;
            lower_limit = [ 69 98 70 ];
            upper_limit = [ 76 104 78 ];
          }
          {
            speed = 5;
            lower_limit = [ 73 100 74 ];
            upper_limit = [ 79 106 81 ];
          }
          {
            speed = 7;
            lower_limit = [ 76 102 77 ];
            upper_limit = [ 83 108 85 ];
          }
          {
            speed = "level auto";
            lower_limit = [ 80 104 82 ];
          }
        ];
      };
    };

    # Skip thinkfan cleanly inside VMs where ThinkPad EC ACPI is absent
    systemd.services.thinkfan.unitConfig.ConditionPathExists = "/proc/acpi/ibm/fan";
    systemd.services.thinkfan-sleep.unitConfig.ConditionPathExists = "/proc/acpi/ibm/fan";
    systemd.services.thinkfan-wakeup.unitConfig.ConditionPathExists = "/proc/acpi/ibm/fan";

    environment.systemPackages = [
      powerCli
      setChargeThresholds
    ];

    security.sudo.extraRules = [
      {
        groups = [ "wheel" ];
        commands = [
          {
            command = "${setChargeThresholds}/bin/set-charge-thresholds";
            options = [ "NOPASSWD" ];
          }
          {
            command = "${pkgs.systemd}/bin/systemctl start ollama.service";
            options = [ "NOPASSWD" ];
          }
          {
            command = "${pkgs.systemd}/bin/systemctl stop ollama.service";
            options = [ "NOPASSWD" ];
          }
        ];
      }
    ];
  };
}
