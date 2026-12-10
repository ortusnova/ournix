{
  meta = {
    kind = "shell";
    id = "plasma-top-3col";
    name = "Plasma 6 Top Panel + 3-Col Tiling";
    description = "Structural KDE Plasma 6 layout with top non-floating panel, 2x2 virtual desktop pager, 3-column KWin horizontal tiling, TaskManager launchers, and Konsole profile. Styled by the active Ournix visual theme.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "plasma6" "kwin" "tiling" "top-panel" "layout" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    compatibleWms = [ "kwin" ];
    layout = {
      panelPosition = "top";
      tiling = "3-column";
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
            size = lib.mkDefault 30;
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
          small = {
            family = lib.mkDefault t.fonts.ui;
            pointSize = 8;
          };
          toolbar = {
            family = lib.mkDefault t.fonts.ui;
            pointSize = lib.mkDefault t.fonts.uiSize;
          };
          menu = {
            family = lib.mkDefault t.fonts.ui;
            pointSize = lib.mkDefault t.fonts.uiSize;
          };
        };

        kwin = {
          virtualDesktops = {
            number = 4;
            rows = 2;
          };
          effects.desktopSwitching.animation = "off";
          tiling = {
            padding = 4;
            layout = {
              id = "3col";
              tiles = {
                layoutDirection = "horizontal";
                tiles = [
                  { width = 0.25; }
                  { width = 0.5; }
                  { width = 0.25; }
                ];
              };
            };
          };
        };

        desktop.mouseActions.verticalScroll = "switchVirtualDesktop";

        input.keyboard = {
          numlockOnStartup = "on";
          repeatDelay = 250;
          repeatRate = 40;
        };

        panels = [
          {
            location = "top";
            height = 40;
            floating = false;
            alignment = "center";
            hiding = "none";
            screen = "all";
            widgets = [
              {
                kickoff = {
                  icon = "start-here-kde";
                  popupHeight = 509;
                  popupWidth = 647;
                };
              }
              {
                pager = {
                  general = {
                    displayedText = "desktopNumber";
                    showApplicationIconsOnWindowOutlines = true;
                  };
                };
              }
              {
                name = "org.kde.plasma.taskmanager";
                config = {
                  General = {
                    showOnlyCurrentScreen = true;
                    groupingStrategy = 0;
                    sortingStrategy = 0;
                    hideLauncherOnStart = false;
                    maxStripes = 2;
                    forceStripes = true;
                    launchers = [
                      "applications:systemsettings.desktop"
                      "applications:org.kde.dolphin.desktop"
                      "applications:firefox.desktop"
                      "applications:org.kde.konsole.desktop"
                    ];
                  };
                };
              }
              "org.kde.plasma.marginsseparator"
              {
                systemTray.items = {
                  shown = [
                    "org.kde.plasma.volume"
                    "org.kde.plasma.bluetooth"
                    "org.kde.plasma.networkmanagement"
                    "org.kde.plasma.battery"
                  ];
                  hidden = [ "org.kde.plasma.clipboard" ];
                  configs.battery.showPercentage = true;
                };
              }
              {
                digitalClock = {
                  date = {
                    enable = true;
                    format = "longDate";
                    position = "belowTime";
                  };
                  time.format = "12h";
                };
              }
              {
                name = "org.kde.plasma.lock_logout";
                config = {
                  General = {
                    show_lockScreen = true;
                    show_requestLogout = false;
                    show_requestLogoutScreen = false;
                    show_requestReboot = true;
                    show_requestShutDown = true;
                    show_suspendToDisk = false;
                    show_suspendToRam = true;
                    show_switchUser = false;
                  };
                };
              }
            ];
          }
        ];

        shortcuts = {
          kwin = {
            "Expose" = [ "Ctrl+F9" "Meta+F9" ];
            "ExposeAll" = [ "Launch (C)" "Ctrl+F10" "Meta+F10" ];
            "ExposeClass" = [ "Ctrl+F7" "Meta+F7" ];
            "Switch to Desktop 1" = [ "Ctrl+F1" "Meta+F1" ];
            "Switch to Desktop 2" = [ "Ctrl+F2" "Meta+F2" ];
            "Switch to Desktop 3" = [ "Ctrl+F3" "Meta+F3" ];
            "Switch to Desktop 4" = [ "Ctrl+F4" "Meta+F4" ];
            "Walk Through Windows" = [ "Alt+Tab" "Meta+Tab" ];
          };
        };

        powerdevil = {
          AC = {
            powerProfile = "balanced";
            autoSuspend.action = "nothing";
            dimDisplay.enable = false;
            turnOffDisplay.idleTimeout = "never";
            whenLaptopLidClosed = "turnOffScreen";
            inhibitLidActionWhenExternalMonitorConnected = false;
            powerButtonAction = "sleep";
          };
          battery = {
            powerProfile = "powerSaving";
            autoSuspend.action = "nothing";
            dimDisplay.enable = false;
            turnOffDisplay.idleTimeout = "never";
            whenLaptopLidClosed = "turnOffScreen";
            powerButtonAction = "sleep";
          };
          lowBattery = {
            powerProfile = "powerSaving";
            autoSuspend.action = "nothing";
            dimDisplay.enable = false;
            turnOffDisplay.idleTimeout = "never";
            whenLaptopLidClosed = "turnOffScreen";
          };
          batteryLevels = {
            criticalLevel = 2;
            criticalAction = "shutDown";
          };
        };

        kscreenlocker = {
          autoLock = false;
          timeout = 0;
        };

        session.general.askForConfirmationOnLogout = false;

        configFile = {
          baloofilerc."Basic Settings"."Indexing-Enabled" = false;

          kiorc.Confirmations = {
            ConfirmDelete = false;
            ConfirmTrash = false;
          };

          krunnerrc.General.FreeFloating = false;
          ksmserverrc.General.shutdownType = 0;

          kdeglobals.General.BrowserApplication = "firefox.desktop";

          kwinrc = {
            "Effect-overview".BorderActivate = 5;
            Windows.TitlebarDoubleClickCommand = "Maximize (vertical only)";
            Xwayland.Scale = 1.9;
            "org.kde.kdecoration2".library = "org.kde.breeze";
          };

          plasma-welcomerc.General.ShouldShow = false;
        };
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
          extraConfig.Scrolling.HistorySize = 10000;
        };
        extraConfig.TabBar.TabBarPosition = "Bottom";
      };
    };
}
