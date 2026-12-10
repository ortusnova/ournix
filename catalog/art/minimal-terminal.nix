{
  meta = {
    kind = "art";
    id = "minimal-terminal";
    name = "Minimal Terminal (Bullet-Train Zsh)";
    description = "Composed showcase: Headless (no WM) + Bullet-Train Zsh/Tmux/Neovim shell + Gruvbox Warm Dark palette.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "headless" "terminal" "zsh" "neovim" "tmux" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    wm = "none";
    shell = "terminal-tmux-zsh";
    theme = "gruvbox-dark";
    desktop = "none";
    preview = {
      summary = "Clean terminal-first environment with Bullet-Train zsh, Neovim, Tmux, and Gruvbox accents.";
      palette = [ "#282828" "#3c3836" "#fabd2f" "#83a598" ];
      fonts = [ "Noto Sans" "Hack" ];
      apps = [ "neovim" "tmux" "zsh" "fzf" "eza" "ripgrep" ];
      screenshots = [ "/screenshots/minimal-terminal.svg" ];
    };
  };
}
