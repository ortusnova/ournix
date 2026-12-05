{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    rustup
    go
    python3
    uv
    nodejs
    pnpm
    bun
    jdk21
    zig
    beamPackages.elixir

    # Native build toolchain
    cmake
    gcc
    gnumake
    pkg-config
  ];
}
