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
  version = "1.41.1";

  src = fetchurl {
    url = "https://github.com/smol-machines/smolvm/releases/download/v${version}/smolvm-${version}-linux-x86_64.tar.gz";
    sha256 = "2960a9a65ec6e4c4939bd3b8eb3d9e28a39ee7992f9213fab68157ba76ff10c7";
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
    # Written by smolvm.nix from upstream's lib/linux-x86_64/libkrun.provenance at v1.41.1.
    libkrun=dab2fe91519a3f671bca821f9327b08da1d06e20
    libkrunfw=0183e7ed19c0da6c6814ff293ec257611fdb45d9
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
