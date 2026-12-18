{
  meta = {
    kind = "profile";
    id = "llm-inference-amd-radiance";
    name = "LLM Inference (AMD ROCm 10.1 + Radiance)";
    description = "Headless AMD GPU inference server with ROCm 10.1 (TheRock) and Radiance for Radiance-supported AMD GPU generations (RDNA4 gfx120x, RDNA3.5 gfx115x, RDNA3 gfx110x, RDNA2 gfx103x, Vega 20 gfx906, CDNA1 gfx908), plus llama-swap, llama.cpp, vLLM helper, key-only SSH, PostgreSQL, and build toolchains.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "server" "ai" "llm" "inference" "headless" "amd" "rocm" "radiance" ];
    platforms = [ "x86_64-linux" ];
    requires = [ "amd-rocm-10-1" ];
    conflicts = [ "workstation-dev" "headless-server" "llm-inference" ];
    cachePolicy = "homelab-cache";
    modules = [
      "core"
      "server-base"
      "server-inference"
      "radiance-inference"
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
