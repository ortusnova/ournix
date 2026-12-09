{
  meta = {
    kind = "shell";
    id = "terminal-tmux-zsh";
    name = "Terminal Shell (Bullet-Train Zsh + Tmux + Neovim)";
    description = "Headless-friendly shell workflow featuring Oh-My-Zsh Bullet-Train Powerline, Neovim Lua config, and Tmux status bar styled by config.ournix.theme.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "headless" "terminal" "zsh" "tmux" "neovim" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    compatibleWms = [ "none" "kwin" "niri" "hyprland" ];
    layout = {
      panelPosition = "tmux-bottom";
      tiling = "tmux-panes";
      launcher = "fzf";
      terminal = "tty";
    };
  };

  nixosModule = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      neovim
      tmux
      fzf
      eza
      ripgrep
      fd
      btop
      bat
    ];
  };

  homeModule = { config, lib, ... }:
    let
      t = config.ournix.theme;
    in
    {
      programs.tmux.extraConfig = lib.mkDefault ''
        set -g status-style "bg=${t.palette.surface},fg=${t.palette.fg}"
        set -g status-left "#[bg=${t.palette.accent},fg=${t.palette.bg},bold] #S #[default] "
        set -g pane-active-border-style "fg=${t.palette.accent}"
        set -g pane-border-style "fg=${t.palette.muted}"
      '';
    };
}
