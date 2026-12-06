{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    # Toolchains & compilers
    gcc
    cmake
    ninja
    gnumake
    pkg-config
    sccache
    rustup
    go
    nodejs
    pnpm
    bun
    android-tools

    # Editors, CLI utilities & ops tooling
    neovim
    git
    gh
    git-lfs
    tmux
    lazygit
    ripgrep
    fd
    eza
    fzf
    bat
    btop
    bottom
    htop
    dust
    duf
    jq
    curl
    wget
    rsync
    unzip
    zip
    tree
    pv
    lsof
    strace
    mtr
    less
    sops
    age
    shellcheck
    talosctl
    kubectl
    helm
    podman-compose
  ];
}
