{
  meta = {
    kind = "module";
    id = "dev-tools";
    name = "Developer CLI & Ops Toolkit";
    description = "Neovim, git, gh, tmux, lazygit, ripgrep, fd, eza, fzf, bat, btop, sops, age, yubikey, kubectl, helm, talosctl, and libvirt/Podman.";
    author = "brian";
    license = "MIT";
    tags = [ "dev" "cli" "git" "kubernetes" "libvirt" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ "core" ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    category = "dev";
  };

  nixosModule = { ... }: {
    imports = [
      ../../modules/workstation/default.nix
    ];
  };
}
