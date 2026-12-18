{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  symlinkJoin,
  glibc,
  linuxHeaders,
  zlib,
  zstd,
  xz,
  bzip2,
  ncurses,
  libxml2,
  elfutils,
  libdrm,
  numactl,
  libffi,
  expat,
  openssl,
  curl,
  sqlite,
  libedit,
  gpuFamily ? "gfx120X",
  hash ? "sha256-mFsPCCaYYppiv9F1n0h0tYthY+397uFM9SlxnJdh3a8=",
}:

let
  gccPrefix = symlinkJoin {
    name = "rocm-10.1-gcc-prefix";
    paths = [
      stdenv.cc.cc
      stdenv.cc.cc.lib
      glibc
      glibc.dev
      linuxHeaders
    ];
    postBuild = ''
      ln -s "$out" "$out/x86_64-unknown-linux-gnu"
    '';
  };
in
stdenv.mkDerivation rec {
  pname = "rocm-10.1";
  version = "10.1.0";

  src = fetchurl {
    url = "https://stable.repo.amd.com/rocm/core/tarball/therock-dist-linux-${gpuFamily}-all-${version}.tar.gz";
    inherit hash;
  };

  nativeBuildInputs = [
    autoPatchelfHook
  ];

  buildInputs = [
    stdenv.cc.cc.lib
    zlib
    zstd
    xz
    bzip2
    ncurses
    libxml2
    elfutils
    libdrm
    numactl
    libffi
    expat
    openssl
    curl
    sqlite
    libedit
  ];

  dontUnpack = true;
  dontStrip = true;
  dontPatchELF = true;
  dontAutoPatchelf = true;

  # Optional tools (profilers, MPI/Fortran/Python plugins) may reference deps
  # not needed by HIP/LLVM/runtime; verify core tools explicitly below.
  autoPatchelfIgnoreMissingDeps = [ "*" ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    tar -xzf "$src" -C "$out"

    # GCC 16 libstdc++ <format> uses [[__gnu__::__noinline__]], which an empty
    # Non-HCC `#define __noinline__` breaks (matches nixpkgs clr-7.2.4).
    substituteInPlace "$out/include/hip/amd_detail/host_defines.h" \
      --replace-fail $'\n#define __noinline__\n#define __forceinline__ inline\n' \
                     $'\n#define __forceinline__ inline\n'

    if [ -f "$out/etc/OpenCL/vendors/amdocl64.icd" ]; then
      echo "$out/lib/libamdocl64.so" > "$out/etc/OpenCL/vendors/amdocl64.icd"
    fi

    addAutoPatchelfSearchPath "$out/lib"
    addAutoPatchelfSearchPath "$out/lib/llvm/lib"
    autoPatchelf "$out/bin" "$out/lib"

    clangVer=$(basename "$(echo "$out"/lib/llvm/lib/clang/[0-9]*)")
    cat > "$out/lib/llvm/bin/x86_64-unknown-linux-gnu.cfg" <<CFGEOF
-resource-dir=$out/lib/llvm/lib/clang/$clangVer
--gcc-toolchain=${gccPrefix}
CFGEOF

    for target in \
      "$out/lib/llvm/bin/clang++" \
      "$out/lib/llvm/bin/lld" \
      "$out/bin/hipcc" \
      "$out/bin/rocminfo" \
      "$out/lib/libamdhip64.so" \
      "$out/lib/libhsa-runtime64.so" \
      "$out/lib/libamd_comgr.so"
    do
      test -e "$target"
      if ldd "$target" | grep -q "not found"; then
        echo "Missing shared dependency in $target:" >&2
        ldd "$target" >&2
        exit 1
      fi
    done

    "$out/lib/llvm/bin/clang++" --version
    "$out/bin/hipcc" --version

    runHook postInstall
  '';

  meta = with lib; {
    description = "AMD TheRock ROCm ${version} SDK and runtime for ${gpuFamily}";
    homepage = "https://github.com/ROCm/TheRock";
    platforms = [ "x86_64-linux" ];
  };
}
