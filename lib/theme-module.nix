{ config, lib, pkgs, ... }:

let
  cfg = config.ournix.theme;
  t = lib.types;

  stripHash = hex: lib.removePrefix "#" hex;
in
{
  options.ournix.theme = {
    name = lib.mkOption {
      type = t.str;
      default = "Midnight Breeze";
      description = "Display name of the active Ournix visual theme.";
    };

    polarity = lib.mkOption {
      type = t.enum [ "dark" "light" ];
      default = "dark";
      description = "Light or dark polarity of the visual theme.";
    };

    palette = {
      bg = lib.mkOption {
        type = t.str;
        default = "#1b1e20";
        description = "Primary background hex color.";
      };
      surface = lib.mkOption {
        type = t.str;
        default = "#232629";
        description = "Elevated surface / panel hex color.";
      };
      fg = lib.mkOption {
        type = t.str;
        default = "#fcfcfc";
        description = "Primary foreground text hex color.";
      };
      muted = lib.mkOption {
        type = t.str;
        default = "#9aa5b1";
        description = "Muted secondary text / inactive border hex color.";
      };
      accent = lib.mkOption {
        type = t.str;
        default = "#3daee9";
        description = "Primary accent hex color.";
      };
      accent2 = lib.mkOption {
        type = t.str;
        default = "#2980b9";
        description = "Secondary accent hex color.";
      };
      success = lib.mkOption {
        type = t.str;
        default = "#2ecc71";
        description = "Success state hex color.";
      };
      warning = lib.mkOption {
        type = t.str;
        default = "#f1c40f";
        description = "Warning state hex color.";
      };
      urgent = lib.mkOption {
        type = t.str;
        default = "#e74c3c";
        description = "Urgent / error state hex color.";
      };
    };

    fonts = {
      ui = lib.mkOption {
        type = t.str;
        default = "Noto Sans";
        description = "Sans-serif UI font family.";
      };
      mono = lib.mkOption {
        type = t.str;
        default = "JetBrainsMono Nerd Font";
        description = "Monospace terminal/editor font family.";
      };
      uiSize = lib.mkOption {
        type = t.int;
        default = 10;
        description = "Base UI font point size.";
      };
      monoSize = lib.mkOption {
        type = t.int;
        default = 10;
        description = "Base monospace font point size.";
      };
    };

    icons = lib.mkOption {
      type = t.str;
      default = "breeze-dark";
      description = "Icon theme identifier.";
    };

    cursor = {
      name = lib.mkOption {
        type = t.str;
        default = "breeze_cursors";
        description = "Cursor theme name.";
      };
      size = lib.mkOption {
        type = t.int;
        default = 24;
        description = "Cursor pixel size.";
      };
    };

    rounding = lib.mkOption {
      type = t.int;
      default = 6;
      description = "Default window/widget corner radius in pixels.";
    };

    opacity = lib.mkOption {
      type = t.float;
      default = 0.95;
      description = "Default bar/panel opacity (0.0 - 1.0).";
    };

    kde = {
      colorScheme = lib.mkOption {
        type = t.str;
        default = "BreezeDark";
        description = "KDE Plasma colorScheme identifier.";
      };
      theme = lib.mkOption {
        type = t.str;
        default = "breeze-dark";
        description = "KDE Plasma Desktop theme identifier.";
      };
      konsoleColorScheme = lib.mkOption {
        type = t.str;
        default = "GreenOnBlack";
        description = "Konsole terminal colorScheme profile name.";
      };
    };
  };

  config = {
    home.packages =
      lib.optional (lib.hasPrefix "Papirus" cfg.icons) pkgs.papirus-icon-theme
      ++ lib.optional (lib.hasPrefix "Bibata" cfg.cursor.name) pkgs.bibata-cursors;

    # Safe default Alacritty styling derived from the active Ournix visual theme
    programs.alacritty.settings = {
      font = {
        normal.family = lib.mkDefault cfg.fonts.mono;
        size = lib.mkDefault cfg.fonts.monoSize;
      };
      colors = {
        primary = {
          background = lib.mkDefault "0x${stripHash cfg.palette.bg}";
          foreground = lib.mkDefault "0x${stripHash cfg.palette.fg}";
        };
        normal = {
          black = lib.mkDefault "0x${stripHash cfg.palette.surface}";
          red = lib.mkDefault "0x${stripHash cfg.palette.urgent}";
          green = lib.mkDefault "0x${stripHash cfg.palette.success}";
          yellow = lib.mkDefault "0x${stripHash cfg.palette.warning}";
          blue = lib.mkDefault "0x${stripHash cfg.palette.accent}";
          magenta = lib.mkDefault "0x${stripHash cfg.palette.accent2}";
          cyan = lib.mkDefault "0x${stripHash cfg.palette.accent}";
          white = lib.mkDefault "0x${stripHash cfg.palette.fg}";
        };
      };
    };
  };
}
