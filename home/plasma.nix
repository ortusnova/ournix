{ lib, ... }:

{
  programs.plasma = {
    enable = true;
    overrideConfig = false;

    workspace = {
      colorScheme = "BreezeLight";
      theme = "breeze-dark";
      iconTheme = "breeze";
      cursor = {
        theme = "breeze_cursors";
        size = 30;
      };
    };

    fonts = {
      general = {
        family = "Noto Sans";
        pointSize = 10;
      };
      fixedWidth = {
        family = "DejaVuSansM Nerd Font Mono";
        pointSize = 10;
      };
      small = {
        family = "Noto Sans";
        pointSize = 8;
      };
      toolbar = {
        family = "Noto Sans";
        pointSize = 10;
      };
      menu = {
        family = "Noto Sans";
        pointSize = 10;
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
      "services/edp-recover.desktop" = {
        "_launch" = "Display";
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

      kcminputrc."Libinput/11311/45/SNSL002D:00 2C2F:002D Touchpad" = {
        ClickMethod = "ClickMethodAreas";
        DisableWhileTyping = true;
        NaturalScroll = false;
        PointerAcceleration = "0.0";
        PointerAccelerationProfile = "Flat";
        TapAndDrag = false;
        TapToClick = false;
      };

      # Disable KDE Welcome Center on first login as a belt-and-suspenders guard
      plasma-welcomerc.General.ShouldShow = false;
    };
  };

  programs.konsole = {
    enable = true;
    defaultProfile = "Arches";
    profiles.Arches = {
      colorScheme = "GreenOnBlack";
      command = "/run/current-system/sw/bin/zsh";
      font = {
        name = "DejaVuSansM Nerd Font Mono";
        size = 10;
      };
      extraConfig.Scrolling.HistorySize = 10000;
    };
    extraConfig.TabBar.TabBarPosition = "Bottom";
  };
}
