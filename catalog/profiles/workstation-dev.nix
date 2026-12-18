{
  meta = {
    kind = "profile";
    id = "workstation-dev";
    name = "Developer Workstation";
    description = "Full interactive workstation with CLI/ops tools, polyglot toolchains, local data services, Podman/libvirt, and SSH off by default.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "workstation" "desktop" "dev" "containers" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ ];
    conflicts = [ "headless-server" "llm-inference" "llm-inference-amd-radiance" ];
    cachePolicy = "nixos-cache";
    modules = [
      "core"
      "dev-tools"
      "dev-toolchains"
      "dev-services"
      "recovery-tools"
    ];
    defaultArt = "midnight-plasma";
    ssh = {
      enable = false;
      openFirewall = false;
    };
  };

  nixosModule = { lib, ... }: {
    # Stronger than core's mkDefault (1000), weaker than user/host normal config (100)
    services.openssh.enable = lib.mkOverride 900 false;
  };
}
