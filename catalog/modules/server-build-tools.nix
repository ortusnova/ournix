{
  meta = {
    kind = "module";
    id = "server-build-tools";
    name = "Headless Server Build & Ops Toolkit";
    description = "Compilers (gcc, cmake, ninja, sccache, rustup, go, node, bun), ops CLI tools, talosctl, kubectl, and helm.";
    author = "brian";
    license = "AGPL-3.0-or-later";
    tags = [ "server" "build" "cli" "kubernetes" ];
    platforms = [ "x86_64-linux" "aarch64-linux" ];
    requires = [ "core" ];
    conflicts = [ ];
    cachePolicy = "nixos-cache";
    category = "server";
  };

  nixosModule = { ... }: {
    imports = [ ../../modules/server/build-tools.nix ];
  };
}
