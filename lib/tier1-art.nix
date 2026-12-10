{ lib }:

let
  # Strict allowlist of nixpkgs attributes permitted in Tier-1 data-only
  # Community Art Packs & Compositions (zero arbitrary Nix code execution).
  tier1Allowlist = {
    wms = [ "kwin" "kwin-arches-patched" "niri" "hyprland" "none" ];
    shells = [ "plasma-top-3col" "plasma-minimal" "waybar-fuzzel-mako" "terminal-tmux-zsh" ];
    desktops = [ "plasma6" "none" ];
    polarities = [ "dark" "light" ];
    colorSchemes = [ "BreezeLight" "BreezeDark" ];
    themes = [ "breeze-dark" "breeze-light" "default" ];
    iconThemes = [ "breeze" "breeze-dark" "Papirus-Dark" "Papirus-Light" "Adwaita" ];
    cursorThemes = [ "breeze_cursors" "Bibata-Modern-Ice" "Bibata-Modern-Classic" ];
    fonts = [
      "JetBrainsMono Nerd Font"
      "DejaVuSansM Nerd Font Mono"
      "Noto Sans"
      "Hack"
    ];
    apps = [
      "firefox"
      "chromium"
      "alacritty"
      "wezterm"
      "neovim"
      "tmux"
      "btop"
      "eza"
      "ripgrep"
      "fd"
      "fzf"
      "bat"
      "vlc"
      "obsidian"
      "vscode"
      "konsole"
      "dolphin"
      "kate"
      "ark"
      "spectacle"
      "gwenview"
    ];
    konsoleColorSchemes = [ "GreenOnBlack" "Breeze" "DarkPastels" ];
    terminals = [ "alacritty" "wezterm" "konsole" "none" ];
    shellsPreset = [ "zsh-bullet-train" "zsh-minimal" ];
  };

  resolveAppPkg = pkgs: name:
    if name == "konsole" then pkgs.kdePackages.konsole
    else if name == "dolphin" then pkgs.kdePackages.dolphin
    else if name == "kate" then pkgs.kdePackages.kate
    else if name == "ark" then pkgs.kdePackages.ark
    else if name == "spectacle" then pkgs.kdePackages.spectacle
    else if name == "gwenview" then pkgs.kdePackages.gwenview
    else pkgs.${name};

  tier1ArtToModules = spec:
    let
      id = spec.id or "custom-art";
      name = spec.name or id;
      desktop = spec.desktop or "plasma6";
      apps = spec.apps or [ ];
      colorScheme = spec.colorScheme or "BreezeDark";
      theme = spec.theme or "breeze-dark";
      iconTheme = spec.iconTheme or "breeze-dark";
      fontMono = spec.fontMono or "JetBrainsMono Nerd Font";
      fontUi = spec.fontUi or "Noto Sans";
      konsoleScheme = spec.konsoleColorScheme or "GreenOnBlack";
      shellPreset = spec.shell or "zsh-bullet-train";
      unknownApps = builtins.filter (a: !(builtins.elem a tier1Allowlist.apps)) apps;
    in
    assert lib.assertMsg (builtins.elem desktop tier1Allowlist.desktops)
      "Tier-1 art '${id}' has unsupported desktop '${desktop}'";
    assert lib.assertMsg (unknownApps == [ ])
      "Tier-1 art '${id}' requests non-allowlisted apps: ${lib.concatStringsSep ", " unknownApps}";
    assert lib.assertMsg (builtins.elem colorScheme tier1Allowlist.colorSchemes)
      "Tier-1 art '${id}' has invalid colorScheme '${colorScheme}'";
    assert lib.assertMsg (builtins.elem theme tier1Allowlist.themes)
      "Tier-1 art '${id}' has invalid theme '${theme}'";
    assert lib.assertMsg (builtins.elem iconTheme tier1Allowlist.iconThemes)
      "Tier-1 art '${id}' has invalid iconTheme '${iconTheme}'";
    {
      meta = {
        kind = "art";
        inherit id name;
        description = spec.description or "Community Tier-1 Desktop Art Pack";
        author = spec.author or "community";
        license = "AGPL-3.0-or-later";
        tags = [ "community" "tier1" desktop ];
        platforms = [ "x86_64-linux" "aarch64-linux" ];
        requires = [ ];
        conflicts = [ ];
        cachePolicy = "nixos-cache";
        inherit desktop;
        wm = if desktop == "plasma6" then "kwin" else "none";
        shell = if desktop == "plasma6" then "plasma-minimal" else "terminal-tmux-zsh";
        theme = "midnight-breeze";
        preview = {
          summary = spec.description or name;
          palette = spec.palette or [ "#1b1e20" "#232629" "#3daee9" "#2ecc71" ];
          fonts = [ fontUi fontMono ];
          inherit apps;
          screenshots = [ ];
        };
      };

      nixosModule = { pkgs, ... }:
        let
          appPkgs = map (resolveAppPkg pkgs) apps;
        in
        if desktop == "plasma6" then
          {
            services.xserver.enable = true;
            services.displayManager.sddm = {
              enable = true;
              wayland.enable = true;
            };
            services.desktopManager.plasma6.enable = true;
            environment.plasma6.excludePackages = with pkgs.kdePackages; [
              plasma-welcome
            ];
            services.pulseaudio.enable = false;
            security.rtkit.enable = true;
            services.pipewire = {
              enable = true;
              alsa.enable = true;
              alsa.support32Bit = true;
              pulse.enable = true;
            };
            hardware.enableRedistributableFirmware = true;
            fonts.packages = with pkgs; [
              noto-fonts
              noto-fonts-color-emoji
              nerd-fonts.jetbrains-mono
              nerd-fonts.dejavu-sans-mono
              hack-font
            ];
            environment.systemPackages = appPkgs ++ [ pkgs.wl-clipboard ];
          }
        else
          {
            environment.systemPackages = appPkgs;
          };

      homeModule = { plasma-manager, ... }:
        if desktop == "plasma6" then
          {
            imports = [
              plasma-manager.homeModules.plasma-manager
              ../home/shell.nix
            ];
            programs.plasma = {
              enable = true;
              overrideConfig = false;
              workspace = {
                inherit colorScheme theme iconTheme;
              };
              fonts = {
                general = { family = fontUi; pointSize = 10; };
                fixedWidth = { family = fontMono; pointSize = 10; };
              };
              configFile.plasma-welcomerc.General.ShouldShow = false;
            };
            programs.konsole = lib.mkIf (builtins.elem "konsole" apps) {
              enable = true;
              defaultProfile = "Ournix";
              profiles.Ournix = {
                colorScheme = konsoleScheme;
                command = "/run/current-system/sw/bin/zsh";
                font = {
                  name = fontMono;
                  size = 10;
                };
              };
            };
          }
        else
          {
            imports = lib.optional (shellPreset == "zsh-bullet-train") ../home/shell.nix;
          };
    };
in
{
  inherit tier1Allowlist tier1ArtToModules resolveAppPkg;
}
