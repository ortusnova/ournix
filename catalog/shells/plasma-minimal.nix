{
  meta = {
    kind = "shell";
    id = "plasma-minimal";
    name = "Plasma 6 Stock Shell";
    description = "Clean upstream KDE Plasma 6 shell layout with welcome nag disabled, themed automatically from config.ournix.theme.";
    author = "ournix";
    license = "AGPL-3.0-or-later";
    tags = [ "plasma6" "kwin" "stock" "clean" "layout" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    compatibleWms = [ "kwin" ];
    layout = {
      panelPosition = "bottom";
      tiling = "floating";
      launcher = "kickoff";
      terminal = "konsole";
    };
  };

  homeModule = { config, lib, plasma-manager, ... }:
    let
      t = config.ournix.theme;
    in
    {
      imports = [ plasma-manager.homeModules.plasma-manager ];

      programs.plasma = {
        enable = true;
        overrideConfig = false;
        workspace = {
          colorScheme = lib.mkDefault t.kde.colorScheme;
          theme = lib.mkDefault t.kde.theme;
          iconTheme = lib.mkDefault t.icons;
          cursor = {
            theme = lib.mkDefault t.cursor.name;
            size = lib.mkDefault t.cursor.size;
          };
        };
        fonts = {
          general = {
            family = lib.mkDefault t.fonts.ui;
            pointSize = lib.mkDefault t.fonts.uiSize;
          };
          fixedWidth = {
            family = lib.mkDefault t.fonts.mono;
            pointSize = lib.mkDefault t.fonts.monoSize;
          };
        };
        configFile.plasma-welcomerc.General.ShouldShow = false;
      };

      programs.konsole = {
        enable = true;
        defaultProfile = "Ournix";
        profiles.Ournix = {
          colorScheme = lib.mkDefault t.kde.konsoleColorScheme;
          command = "/run/current-system/sw/bin/zsh";
          font = {
            name = lib.mkDefault t.fonts.mono;
            size = lib.mkDefault t.fonts.monoSize;
          };
        };
      };
    };
}
