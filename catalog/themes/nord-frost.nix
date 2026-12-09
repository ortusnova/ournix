{
  meta = {
    kind = "theme";
    id = "nord-frost";
    name = "Nord Frost";
    description = "Arctic Polar Night and Frost blue-teal palette with Papirus-Dark icons, Bibata-Modern-Ice cursors, and JetBrainsMono Nerd Font.";
    author = "ournix";
    license = "AGPL-3.0-or-later";
    tags = [ "dark" "nord" "frost" "blue" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    polarity = "dark";
    palette = {
      bg = "#2e3440";
      surface = "#3b4252";
      fg = "#eceff4";
      muted = "#d8dee9";
      accent = "#88c0d0";
      accent2 = "#81a1c1";
      success = "#a3be8c";
      warning = "#ebcb8b";
      urgent = "#bf616a";
    };
    swatches = [ "#2e3440" "#3b4252" "#88c0d0" "#a3be8c" ];
    fonts = {
      ui = "Noto Sans";
      mono = "JetBrainsMono Nerd Font";
    };
    icons = "Papirus-Dark";
    cursor = "Bibata-Modern-Ice";
    rounding = 8;
  };

  homeModule = { ... }: {
    ournix.theme = {
      name = "Nord Frost";
      polarity = "dark";
      palette = {
        bg = "#2e3440";
        surface = "#3b4252";
        fg = "#eceff4";
        muted = "#d8dee9";
        accent = "#88c0d0";
        accent2 = "#81a1c1";
        success = "#a3be8c";
        warning = "#ebcb8b";
        urgent = "#bf616a";
      };
      fonts = {
        ui = "Noto Sans";
        mono = "JetBrainsMono Nerd Font";
        uiSize = 10;
        monoSize = 10;
      };
      icons = "Papirus-Dark";
      cursor = {
        name = "Bibata-Modern-Ice";
        size = 24;
      };
      rounding = 8;
      kde = {
        colorScheme = "BreezeDark";
        theme = "breeze-dark";
        konsoleColorScheme = "Breeze";
      };
    };
  };
}
