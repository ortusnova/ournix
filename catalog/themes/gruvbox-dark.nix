{
  meta = {
    kind = "theme";
    id = "gruvbox-dark";
    name = "Gruvbox Warm Dark";
    description = "Retro warm charcoal palette with goldenrod/aqua accents, Hack monospace typography, and Papirus-Dark icons.";
    author = "ournix";
    license = "AGPL-3.0-or-later";
    tags = [ "dark" "gruvbox" "warm" "retro" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    polarity = "dark";
    palette = {
      bg = "#282828";
      surface = "#3c3836";
      fg = "#ebdbb2";
      muted = "#a89984";
      accent = "#fabd2f";
      accent2 = "#83a598";
      success = "#b8bb26";
      warning = "#fe8019";
      urgent = "#fb4934";
    };
    swatches = [ "#282828" "#3c3836" "#fabd2f" "#83a598" ];
    fonts = {
      ui = "Noto Sans";
      mono = "Hack";
    };
    icons = "Papirus-Dark";
    cursor = "breeze_cursors";
    rounding = 4;
  };

  homeModule = { ... }: {
    ournix.theme = {
      name = "Gruvbox Warm Dark";
      polarity = "dark";
      palette = {
        bg = "#282828";
        surface = "#3c3836";
        fg = "#ebdbb2";
        muted = "#a89984";
        accent = "#fabd2f";
        accent2 = "#83a598";
        success = "#b8bb26";
        warning = "#fe8019";
        urgent = "#fb4934";
      };
      fonts = {
        ui = "Noto Sans";
        mono = "Hack";
        uiSize = 10;
        monoSize = 10;
      };
      icons = "Papirus-Dark";
      cursor = {
        name = "breeze_cursors";
        size = 24;
      };
      rounding = 4;
      kde = {
        colorScheme = "BreezeDark";
        theme = "breeze-dark";
        konsoleColorScheme = "GreenOnBlack";
      };
    };
  };
}
