{
  lib,
  stdenv,
  cmake,
  ninja,
  pkg-config,
  ffmpeg,
  rocm,
  radianceSrc,
  gpuTargets ? "gfx1201",
}:

stdenv.mkDerivation {
  pname = "radiance";
  version = radianceSrc.shortRev or "dev";

  src = radianceSrc;

  hardeningDisable = [ "format" ];

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    rocm
  ];

  buildInputs = [
    ffmpeg
    rocm
  ];

  env = {
    ROCM_PATH = "${rocm}";
    HIP_PATH = "${rocm}";
    DEVICE_LIB_PATH = "${rocm}/lib/llvm/amdgcn/bitcode";
    HIP_DEVICE_LIB_PATH = "${rocm}/lib/llvm/amdgcn/bitcode";
  };

  cmakeFlags = [
    "-DCMAKE_BUILD_TYPE=Release"
    "-DRAD_BUILD_TESTS=OFF"
    "-DRAD_WITH_HIP=ON"
    "-DRAD_WITH_FFMPEG=ON"
    "-DRAD_GPU_TARGETS=${gpuTargets}"
    "-DCMAKE_HIP_COMPILER=${rocm}/lib/llvm/bin/clang++"
    "-DCMAKE_INSTALL_RPATH=${lib.makeLibraryPath [ ffmpeg rocm stdenv.cc.cc.lib ]}"
    "-DCMAKE_INSTALL_RPATH_USE_LINK_PATH=ON"
    "-DCMAKE_EXE_LINKER_FLAGS=-Wl,--dynamic-linker=${stdenv.cc.libc}/lib/ld-linux-x86-64.so.2"
  ];

  preConfigure = ''
    cmakeFlagsArray+=("-DCMAKE_HIP_FLAGS=--rocm-path=${rocm} --no-offload-compress")
  '';

  postFixup = ''
    for bin in "$out"/bin/* "$out"/share/radiance/kernels/*.so "$out"/share/radiance/architectures/*.so "$out"/share/radiance/quantizers/*.so; do
      if [ -f "$bin" ] && file "$bin" | grep -q ELF; then
        if ldd "$bin" 2>/dev/null | grep -q "not found"; then
          echo "Error: missing shared library in $bin" >&2
          ldd "$bin" >&2
          exit 1
        fi
        if readelf -S "$bin" 2>/dev/null | grep -q "\.hip_fatbin"; then
          objcopy --dump-section .hip_fatbin="$TMPDIR/fatbin.check" "$bin"
          if grep -aq "CCOB" "$TMPDIR/fatbin.check"; then
            echo "Error: compressed offload bundle (CCOB) found in $bin" >&2
            rm -f "$TMPDIR/fatbin.check"
            exit 1
          fi
          rm -f "$TMPDIR/fatbin.check"
        fi
      fi
    done
  '';

  meta = with lib; {
    description = "Standalone C++20/HIP LLM inference server for AMD GPUs (RDNA4, RDNA3.5, RDNA3, RDNA2, Vega 20, CDNA1)";
    homepage = "https://codeberg.org/StillDeadcode/radiance";
    platforms = [ "x86_64-linux" ];
  };
}
