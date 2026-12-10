{
  meta = {
    kind = "shell";
    id = "waybar-fuzzel-mako";
    name = "Waybar + Fuzzel + Mako Bar Shell";
    description = "WM-agnostic Wayland shell layout combining a top Waybar status bar, Fuzzel app launcher, Mako notifications, and Alacritty — all CSS/ini colors and fonts driven by config.ournix.theme.";
    author = "ournix";
    license = "AGPL-3.0-or-later";
    tags = [ "wayland" "waybar" "fuzzel" "mako" "niri" "hyprland" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    compatibleWms = [ "niri" "hyprland" ];
    layout = {
      panelPosition = "top";
      tiling = "compositor-native";
      launcher = "fuzzel";
      terminal = "alacritty";
    };
  };

  nixosModule = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      waybar
      fuzzel
      mako
      alacritty
    ];
  };

  homeModule = { config, lib, ... }:
    let
      t = config.ournix.theme;
      stripHash = hex: lib.removePrefix "#" hex;
      radius = toString t.rounding;
    in
    {
      programs.alacritty.enable = true;

      programs.waybar = {
        enable = true;
        settings = {
          mainBar = {
            layer = "top";
            position = "top";
            height = 34;
            spacing = 6;
            modules-left = [ "clock" ];
            modules-center = [ ];
            modules-right = [ "pulseaudio" "network" "battery" ];
            clock = {
              format = "{:%a %b %d  %H:%M}";
            };
            pulseaudio = {
              format = "VOL {volume}%";
              format-muted = "MUTED";
            };
            network = {
              format-wifi = "WIFI {signalStrength}%";
              format-ethernet = "ETH";
              format-disconnected = "OFFLINE";
            };
            battery = {
              format = "BAT {capacity}%";
            };
          };
        };
        style = ''
          * {
            font-family: "${t.fonts.ui}", "${t.fonts.mono}", sans-serif;
            font-size: 13px;
            border: none;
            border-radius: 0;
          }
          window#waybar {
            background: ${t.palette.bg};
            color: ${t.palette.fg};
            border-bottom: 2px solid ${t.palette.accent};
          }
          #clock, #pulseaudio, #network, #battery {
            background: ${t.palette.surface};
            color: ${t.palette.fg};
            padding: 3px 10px;
            margin: 4px 3px;
            border-radius: ${radius}px;
          }
          #clock {
            border-left: 3px solid ${t.palette.accent};
          }
          #battery.critical, #network.disconnected {
            background: ${t.palette.urgent};
            color: ${t.palette.bg};
          }
        '';
      };

      programs.fuzzel = {
        enable = true;
        settings = {
          main = {
            font = "${t.fonts.ui}:size=11";
            icon-theme = t.icons;
            terminal = "alacritty";
            width = 42;
          };
          colors = {
            background = "${stripHash t.palette.bg}ee";
            text = "${stripHash t.palette.fg}ff";
            match = "${stripHash t.palette.accent}ff";
            selection = "${stripHash t.palette.surface}ff";
            selection-text = "${stripHash t.palette.fg}ff";
            selection-match = "${stripHash t.palette.accent2}ff";
            border = "${stripHash t.palette.accent}ff";
          };
          border = {
            width = 2;
            radius = t.rounding;
          };
        };
      };

      services.mako = {
        enable = true;
        settings = {
          font = "${t.fonts.ui} 10";
          background-color = t.palette.surface;
          text-color = t.palette.fg;
          border-color = t.palette.accent;
          border-size = 2;
          border-radius = t.rounding;
          default-timeout = 5000;
        };
      };

      xdg.configFile."niri/config.kdl".text = ''
        spawn-at-startup "waybar"
        spawn-at-startup "mako"

        layout {
          gaps 8
          focus-ring {
            width 2
            active-color "${t.palette.accent}"
            inactive-color "${t.palette.surface}"
          }
        }

        binds {
          Mod+Return { spawn "alacritty"; }
          Mod+D { spawn "fuzzel"; }
          Mod+Q { close-window; }
          Mod+Shift+E { quit; }
        }
      '';

      xdg.configFile."hypr/hyprland.conf".text = ''
        exec-once = waybar
        exec-once = mako

        general {
          gaps_in = 4
          gaps_out = 8
          border_size = 2
          col.active_border = rgb(${stripHash t.palette.accent}) rgb(${stripHash t.palette.accent2}) 45deg
          col.inactive_border = rgb(${stripHash t.palette.surface})
        }

        decoration {
          rounding = ${radius}
        }

        $mainMod = SUPER
        bind = $mainMod, Return, exec, alacritty
        bind = $mainMod, D, exec, fuzzel
        bind = $mainMod, Q, killactive
        bind = $mainMod SHIFT, E, exit
      '';
    };
}
