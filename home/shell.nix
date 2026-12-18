{ config, pkgs, ... }:

let
  omzCustom = pkgs.runCommand "omz-custom" { } ''
    mkdir -p $out/themes
    cp ${./files/bullet-train.zsh-theme} $out/themes/bullet-train.zsh-theme
  '';
in
{
  programs.zsh = {
    enable = true;
    dotDir = config.home.homeDirectory;

    history = {
      size = 10000;
      save = 10000;
      path = "${config.home.homeDirectory}/.zsh_history";
      share = false;
      append = true;
    };

    oh-my-zsh = {
      enable = true;
      custom = "${omzCustom}";
      theme = "bullet-train";
      plugins = [
        "fzf"
        "git"
        "ssh-agent"
      ];
      extraConfig = ''
        HYPHEN_INSENSITIVE="true"
        zstyle :omz:plugins:ssh-agent lazy yes
      '';
    };

    shellAliases = {
      ls = "eza --icons=always";
      ll = "eza -la --icons=always";
      grep = "rg";
      find = "fd";
      top = "btop";
      open = "xdg-open";
      fixmouse = "printf '\\e[?1000l\\e[?1002l\\e[?1003l\\e[?1006l'";
    };

    initContent = ''
      # Per-session up/down history cycling (Ctrl+R remains global via fzf)
      setopt INC_APPEND_HISTORY
      unsetopt SHARE_HISTORY
      bindkey '^[[A' up-line-or-history
      bindkey '^[[B' down-line-or-history

      if command -v mise >/dev/null 2>&1; then
        eval "$(mise activate zsh)"
      fi

      # Optional user-local environment & secrets (never tracked in git)
      [ -f "$HOME/.config/env.local.sh" ] && source "$HOME/.config/env.local.sh"
    '';
  };

  programs.neovim = {
    enable = true;
    defaultEditor = true;
    viAlias = true;
    vimAlias = true;
    initLua = ''
      vim.opt.number = true
      vim.opt.relativenumber = true
      vim.opt.expandtab = true
      vim.opt.shiftwidth = 4
      vim.opt.tabstop = 4
      vim.opt.termguicolors = true
      vim.opt.clipboard = "unnamedplus"
    '';
  };

  programs.tmux = {
    enable = true;
    mouse = true;
    historyLimit = 10000;
  };

  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
  };

  programs.git = {
    enable = true;
    lfs.enable = true;
  };

  home.sessionPath = [
    "$HOME/.local/bin"
    "$HOME/go/bin"
    "$HOME/.cargo/bin"
  ];
}
