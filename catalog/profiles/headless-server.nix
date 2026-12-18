{
  meta = {
    kind = "profile";
    id = "headless-server";
    name = "Headless Server";
    description = "Hardened headless server with key-only OpenSSH, Mosh, Podman, PostgreSQL, build/ops tools, and firewall open for SSH.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "server" "headless" "ssh" "postgres" "podman" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ "workstation-dev" "llm-inference-amd-radiance" ];
    cachePolicy = "nixos-cache";
    modules = [
      "core"
      "server-base"
      "server-build-tools"
      "containers"
    ];
    defaultArt = "minimal-terminal";
    ssh = {
      enable = true;
      openFirewall = true;
    };
  };

  nixosModule = { lib, ... }: {
    services.openssh.openFirewall = lib.mkDefault true;
  };
}
