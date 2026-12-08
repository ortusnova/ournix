{
  meta = {
    kind = "module";
    id = "server-inference";
    name = "LLM Inference Node Stack";
    description = "Radiance, llama-swap, llama-cpp-vulkan + ROCm wrappers, vLLM ROCm setup helper, and nix-ld runtime libs.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "ai" "llm" "inference" "llama-cpp" "radiance" ];
    platforms = [ "x86_64-linux" ];
    requires = [ "core" ];
    conflicts = [ ];
    cachePolicy = "homelab-cache";
    category = "ai";
  };

  nixosModule = { ... }: {
    imports = [ ../../modules/server/inference.nix ];
  };
}
