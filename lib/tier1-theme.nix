{ lib }:

let
  tier1ThemeAllowlist = {
    polarities = [ "dark" "light" ];
    fonts = [
      "Noto Sans"
      "JetBrainsMono Nerd Font"
      "DejaVuSansM Nerd Font Mono"
      "Hack"
    ];
    iconThemes = [
      "breeze"
      "breeze-dark"
      "Papirus-Dark"
      "Papirus-Light"
      "Adwaita"
    ];
    cursorThemes = [
      "breeze_cursors"
      "Bibata-Modern-Ice"
      "Bibata-Modern-Classic"
    ];
    kdeColorSchemes = [ "BreezeDark" "BreezeLight" ];
    kdeThemes = [ "breeze-dark" "breeze-light" "default" ];
    konsoleColorSchemes = [ "GreenOnBlack" "Breeze" "DarkPastels" ];
  };

  isHexColor = val:
    builtins.isString val && (builtins.match "^#[0-9a-fA-F]{6}$" val) != null;

  paletteKeys = [ "bg" "surface" "fg" "muted" "accent" "accent2" "success" "warning" "urgent" ];

  tier1ThemeToUnit = spec:
    let
      id = spec.id or "custom-theme";
      name = spec.name or id;
      author = spec.author or "community";
      description = spec.description or "Community Tier-1 Visual Theme";
      polarity = spec.polarity or "dark";

      rawPalette = spec.palette or { };
      palette = {
        bg = rawPalette.bg or "#1b1e20";
        surface = rawPalette.surface or "#232629";
        fg = rawPalette.fg or "#fcfcfc";
        muted = rawPalette.muted or "#9aa5b1";
        accent = rawPalette.accent or "#3daee9";
        accent2 = rawPalette.accent2 or "#2980b9";
        success = rawPalette.success or "#2ecc71";
        warning = rawPalette.warning or "#f1c40f";
        urgent = rawPalette.urgent or "#e74c3c";
      };

      invalidColors = builtins.filter (k: !(isHexColor palette.${k})) paletteKeys;

      fontUi = spec.fontUi or "Noto Sans";
      fontMono = spec.fontMono or "JetBrainsMono Nerd Font";
      iconTheme = spec.iconTheme or (if polarity == "light" then "breeze" else "breeze-dark");
      cursorTheme = spec.cursorTheme or "breeze_cursors";
      roundingRaw = spec.rounding or 6;
      rounding =
        if roundingRaw < 0 then 0
        else if roundingRaw > 32 then 32
        else roundingRaw;

      kdeColorScheme =
        spec.kdeColorScheme or (if polarity == "light" then "BreezeLight" else "BreezeDark");
      kdeTheme =
        spec.kdeTheme or (if polarity == "light" then "breeze-light" else "breeze-dark");
      konsoleColorScheme = spec.konsoleColorScheme or "GreenOnBlack";

      swatches = [ palette.bg palette.surface palette.accent palette.accent2 ];
    in
    assert lib.assertMsg (builtins.elem polarity tier1ThemeAllowlist.polarities)
      "Tier-1 theme '${id}' has invalid polarity '${polarity}'";
    assert lib.assertMsg (invalidColors == [ ])
      "Tier-1 theme '${id}' has invalid hex colors for: ${lib.concatStringsSep ", " invalidColors}";
    assert lib.assertMsg (builtins.elem fontUi tier1ThemeAllowlist.fonts)
      "Tier-1 theme '${id}' has unsupported fontUi '${fontUi}'";
    assert lib.assertMsg (builtins.elem fontMono tier1ThemeAllowlist.fonts)
      "Tier-1 theme '${id}' has unsupported fontMono '${fontMono}'";
    assert lib.assertMsg (builtins.elem iconTheme tier1ThemeAllowlist.iconThemes)
      "Tier-1 theme '${id}' has unsupported iconTheme '${iconTheme}'";
    assert lib.assertMsg (builtins.elem cursorTheme tier1ThemeAllowlist.cursorThemes)
      "Tier-1 theme '${id}' has unsupported cursorTheme '${cursorTheme}'";
    assert lib.assertMsg (builtins.elem kdeColorScheme tier1ThemeAllowlist.kdeColorSchemes)
      "Tier-1 theme '${id}' has unsupported kdeColorScheme '${kdeColorScheme}'";
    assert lib.assertMsg (builtins.elem kdeTheme tier1ThemeAllowlist.kdeThemes)
      "Tier-1 theme '${id}' has unsupported kdeTheme '${kdeTheme}'";
    assert lib.assertMsg (builtins.elem konsoleColorScheme tier1ThemeAllowlist.konsoleColorSchemes)
      "Tier-1 theme '${id}' has unsupported konsoleColorScheme '${konsoleColorScheme}'";
    {
      meta = {
        kind = "theme";
        inherit id name description author polarity palette swatches;
        license = "AGPL-3.0-or-later";
        tags = [ "community" "tier1" polarity ];
        platforms = [ "x86_64-linux" "aarch64-linux" ];
        requires = [ ];
        conflicts = [ ];
        cachePolicy = "nixos-cache";
        fonts = {
          ui = fontUi;
          mono = fontMono;
        };
        icons = iconTheme;
        cursor = cursorTheme;
        inherit rounding;
      };

      homeModule = { lib, ... }: {
        ournix.theme = {
          inherit name polarity palette rounding;
          fonts = {
            ui = fontUi;
            mono = fontMono;
          };
          icons = iconTheme;
          cursor = {
            name = cursorTheme;
            size = 24;
          };
          kde = {
            colorScheme = kdeColorScheme;
            theme = kdeTheme;
            inherit konsoleColorScheme;
          };
        };
      };
    };
in
{
  inherit tier1ThemeAllowlist tier1ThemeToUnit;
}
