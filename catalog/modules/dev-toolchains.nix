{
  meta = {
    kind = "module";
    id = "dev-toolchains";
    name = "Polyglot Language Toolchains";
    description = "Rust (rustup), Go, Python + uv, Node.js, pnpm, Bun, JDK 21, Zig, Elixir, CMake, GCC, and pkg-config.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "rust" "go" "python" "node" "zig" "compilers" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ "core" ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    category = "dev";
  };

  nixosModule = { ... }: {
    imports = [ ../../modules/workstation/toolchains.nix ];
  };
}
