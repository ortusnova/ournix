{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  bash,
  coreutils,
  zlib,
  zstd,
  openssl,
  libdrm,
  libglvnd,
  mesa,
  vulkan-loader,
}:

stdenv.mkDerivation rec {
  pname = "smolvm";
  version = "1.37.7";

  src = fetchurl {
    url = "https://github.com/smol-machines/smolvm/releases/download/v${version}/smolvm-${version}-linux-x86_64.tar.gz";
    sha256 = "be1fc77abb10e8af9b54b72baf643aa26f2029d55581cd69e6f625c9562b6248";
  };

  nativeBuildInputs = [
    autoPatchelfHook
  ];

  buildInputs = [
    stdenv.cc.cc.lib
    zlib
    zstd
    openssl
    libdrm
    libglvnd
    mesa
    vulkan-loader
  ];

  # Preserve embedded musl agent-rootfs/ (including /etc/mtab -> /proc/mounts)
  # and kernel libkrunfw.so.5.5.0 verbatim; we autoPatchelf only the host ELFs
  # inside installPhase.
  dontAutoPatchelf = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/smolvm" "$out/bin"
    cp -a . "$out/share/smolvm/"

    cat > "$out/share/smolvm/lib/libkrun.provenance" <<'EOF'
    # Written by smolvm.nix from upstream's lib/linux-x86_64/libkrun.provenance at v1.37.7.
    libkrun=7641156ec061e9ce330ec262998111b2c9284ff3
    libkrunfw=216959180aca9b7c56125d48a121ae91f0b77d03
    EOF

    substituteInPlace "$out/share/smolvm/smolvm" \
      --replace-fail '#!/usr/bin/env bash' '#!${bash}/bin/bash' \
      --replace-fail 'set -e' $'set -e\nexport PATH="${coreutils}/bin''${PATH:+:$PATH}"'
    chmod +x "$out/share/smolvm/smolvm"

    addAutoPatchelfSearchPath "$out/share/smolvm/lib"
    # virgl_render_server has non-contiguous SHT_NOTE sections that patchelf
    # rejects; headless VMs do not use GPU virgl, and programs.nix-ld covers it.
    autoPatchelf \
      "$out/share/smolvm/smolvm-bin" \
      "$out/share/smolvm/containerd-shim-smolvm-v2" \
      "$out/share/smolvm/lib/libkrun.so" \
      "$out/share/smolvm/lib/libvirglrenderer.so.1.11.0" \
      "$out/share/smolvm/lib/libepoxy.so.0.0.0"

    ln -s ../share/smolvm/smolvm "$out/bin/smolvm"

    runHook postInstall
  '';

  meta = with lib; {
    description = "OCI-native microVM runtime (prebuilt v${version} host binaries)";
    homepage = "https://github.com/smol-machines/smolvm";
    platforms = [ "x86_64-linux" ];
  };
}
