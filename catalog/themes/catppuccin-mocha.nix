{
  meta = {
    kind = "theme";
    id = "catppuccin-mocha";
    name = "Catppuccin Mocha";
    description = "Soothing pastel-on-espresso palette with sapphire/mauve accents, Papirus-Dark icons, and Bibata-Modern-Classic cursors.";
    author = "ournix";
    license = "AGPL-3.0-or-later";
    tags = [ "dark" "catppuccin" "mocha" "pastel" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    polarity = "dark";
    palette = {
      bg = "#1e1e2e";
      surface = "#313244";
      fg = "#cdd6f4";
      muted = "#a6adc8";
      accent = "#89b4fa";
      accent2 = "#cba6f7";
      success = "#a6e3a1";
      warning = "#f9e2af";
      urgent = "#f38ba8";
    };
    swatches = [ "#1e1e2e" "#313244" "#89b4fa" "#cba6f7" ];
    fonts = {
      ui = "Noto Sans";
      mono = "JetBrainsMono Nerd Font";
    };
    icons = "Papirus-Dark";
    cursor = "Bibata-Modern-Classic";
    rounding = 10;
  };

  homeModule = { ... }: {
    ournix.theme = {
      name = "Catppuccin Mocha";
      polarity = "dark";
      palette = {
        bg = "#1e1e2e";
        surface = "#313244";
        fg = "#cdd6f4";
        muted = "#a6adc8";
        accent = "#89b4fa";
        accent2 = "#cba6f7";
        success = "#a6e3a1";
        warning = "#f9e2af";
        urgent = "#f38ba8";
      };
      fonts = {
        ui = "Noto Sans";
        mono = "JetBrainsMono Nerd Font";
        uiSize = 10;
        monoSize = 10;
      };
      icons = "Papirus-Dark";
      cursor = {
        name = "Bibata-Modern-Classic";
        size = 24;
      };
      rounding = 10;
      kde = {
        colorScheme = "BreezeDark";
        theme = "breeze-dark";
        konsoleColorScheme = "DarkPastels";
      };
    };
  };
}
