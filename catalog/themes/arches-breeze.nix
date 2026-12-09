{
  meta = {
    kind = "theme";
    id = "arches-breeze";
    name = "Arches Breeze Contrast";
    description = "High-clarity contrast palette pairing BreezeLight app surfaces with dark breeze shell chrome, Noto Sans UI, DejaVuSansM Nerd Font Mono, and GreenOnBlack terminal tokens.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "breeze" "light-dark" "contrast" "plasma" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    polarity = "light";
    palette = {
      bg = "#eff0f1";
      surface = "#232629";
      fg = "#232629";
      muted = "#7f8c8d";
      accent = "#3daee9";
      accent2 = "#2ecc71";
      success = "#2ecc71";
      warning = "#f67400";
      urgent = "#da4453";
    };
    swatches = [ "#eff0f1" "#232629" "#3daee9" "#2ecc71" ];
    fonts = {
      ui = "Noto Sans";
      mono = "DejaVuSansM Nerd Font Mono";
    };
    icons = "breeze";
    cursor = "breeze_cursors";
    rounding = 4;
  };

  homeModule = { ... }: {
    ournix.theme = {
      name = "Arches Breeze Contrast";
      polarity = "light";
      palette = {
        bg = "#eff0f1";
        surface = "#232629";
        fg = "#232629";
        muted = "#7f8c8d";
        accent = "#3daee9";
        accent2 = "#2ecc71";
        success = "#2ecc71";
        warning = "#f67400";
        urgent = "#da4453";
      };
      fonts = {
        ui = "Noto Sans";
        mono = "DejaVuSansM Nerd Font Mono";
        uiSize = 10;
        monoSize = 10;
      };
      icons = "breeze";
      cursor = {
        name = "breeze_cursors";
        size = 30;
      };
      rounding = 4;
      kde = {
        colorScheme = "BreezeLight";
        theme = "breeze-dark";
        konsoleColorScheme = "GreenOnBlack";
      };
    };
  };
}
