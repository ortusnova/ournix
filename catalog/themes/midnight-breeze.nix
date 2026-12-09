{
  meta = {
    kind = "theme";
    id = "midnight-breeze";
    name = "Midnight Breeze";
    description = "Sleek dark obsidian palette with KDE Plasma sky-blue accents, JetBrainsMono Nerd Font, and Breeze Dark icons.";
    author = "ournix";
    license = "AGPL-3.0-or-later";
    tags = [ "dark" "breeze" "blue" "default" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    polarity = "dark";
    palette = {
      bg = "#1b1e20";
      surface = "#232629";
      fg = "#fcfcfc";
      muted = "#9aa5b1";
      accent = "#3daee9";
      accent2 = "#2980b9";
      success = "#2ecc71";
      warning = "#f1c40f";
      urgent = "#e74c3c";
    };
    swatches = [ "#1b1e20" "#232629" "#3daee9" "#fcfcfc" ];
    fonts = {
      ui = "Noto Sans";
      mono = "JetBrainsMono Nerd Font";
    };
    icons = "breeze-dark";
    cursor = "breeze_cursors";
    rounding = 6;
  };

  homeModule = { ... }: {
    ournix.theme = {
      name = "Midnight Breeze";
      polarity = "dark";
      palette = {
        bg = "#1b1e20";
        surface = "#232629";
        fg = "#fcfcfc";
        muted = "#9aa5b1";
        accent = "#3daee9";
        accent2 = "#2980b9";
        success = "#2ecc71";
        warning = "#f1c40f";
        urgent = "#e74c3c";
      };
      fonts = {
        ui = "Noto Sans";
        mono = "JetBrainsMono Nerd Font";
        uiSize = 10;
        monoSize = 10;
      };
      icons = "breeze-dark";
      cursor = {
        name = "breeze_cursors";
        size = 24;
      };
      rounding = 6;
      kde = {
        colorScheme = "BreezeDark";
        theme = "breeze-dark";
        konsoleColorScheme = "GreenOnBlack";
      };
    };
  };
}
