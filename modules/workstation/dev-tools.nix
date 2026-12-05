{ config, lib, pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    # Editors & CLI tools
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
    dust
    duf
    jq
    curl
    wget
    rsync
    unzip
    unrar
    tree
    pv
    lsof
    strace
    mosh
    mtr
    whois
    less

    # Secrets & security
    sops
    age
    age-plugin-yubikey
    yubikey-manager
    mkcert

    # Cloud / devops / runtime management
    mise
    kubectl
    helm
    talosctl

    # Containers
    podman-compose
  ];

  virtualisation.podman = {
    enable = true;
    dockerCompat = false;
    defaultNetwork.settings.dns_enabled = true;
  };

  virtualisation.libvirtd = lib.mkIf config.workstation.libvirt.enable {
    enable = true;
    qemu = {
      package = pkgs.qemu_kvm;
      swtpm.enable = true;
    };
  };

  programs.virt-manager.enable = config.workstation.libvirt.enable;
}
