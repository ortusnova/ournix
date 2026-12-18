{
  meta = {
    kind = "profile";
    id = "llm-inference";
    name = "LLM Inference & Build Server";
    description = "Headless inference node with llama-swap, llama.cpp, vLLM setup, key-only SSH, PostgreSQL, and build toolchains.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "server" "ai" "llm" "inference" "headless" ];
    platforms = [ "x86_64-linux" ];
    requires = [ ];
    conflicts = [ "workstation-dev" "llm-inference-amd-radiance" ];
    cachePolicy = "homelab-cache";
    modules = [
      "core"
      "server-base"
      "server-inference"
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
