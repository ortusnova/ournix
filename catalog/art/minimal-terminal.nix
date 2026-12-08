{
  meta = {
    kind = "art";
    id = "minimal-terminal";
    name = "Minimal Terminal (Bullet-Train Zsh)";
    description = "Headless-friendly aesthetic: Oh-My-Zsh with Bullet-Train Powerline prompt, Neovim init.lua, Tmux mouse/history, fzf, and eza aliases.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "headless" "terminal" "zsh" "neovim" "tmux" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    desktop = "none";
    preview = {
      summary = "Clean terminal-first environment with Bullet-Train zsh theme, Neovim Lua config, and Tmux.";
      palette = [ "#18181b" "#27272a" "#22c55e" "#eab308" ];
      fonts = [ "JetBrainsMono Nerd Font" ];
      apps = [ "neovim" "tmux" "zsh" "fzf" "eza" "ripgrep" ];
      screenshots = [ ];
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

  homeModule = { ... }: {
    imports = [ ../../home/shell.nix ];
  };
}
