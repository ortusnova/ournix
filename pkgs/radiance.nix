{
  lib,
  stdenv,
  cmake,
  ninja,
  pkg-config,
  ffmpeg,
  rocmPackages,
  symlinkJoin,
  radianceSrc,
}:

let
  rocmEnv = symlinkJoin {
    name = "rocm-radiance-env";
    paths = with rocmPackages; [
      clr
      rocm-runtime
      rocm-device-libs
      rocm-comgr
      rocprofiler-register
      llvm.clang
      llvm.lld
    ];
  };
in
stdenv.mkDerivation {
  pname = "radiance";
  version = "2.6.0";

  src = radianceSrc;

  hardeningDisable = [ "format" ];

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    rocmEnv
  ];

  buildInputs = [
    ffmpeg
    rocmPackages.clr
    rocmPackages.rocm-runtime
    rocmPackages.rocm-device-libs
    rocmPackages.rocm-comgr
    rocmPackages.rocprofiler-register
  ];

  env = {
    ROCM_PATH = "${rocmEnv}";
    HIP_PATH = "${rocmPackages.clr}";
    DEVICE_LIB_PATH = "${rocmPackages.rocm-device-libs}/amdgcn/bitcode";
    HIP_DEVICE_LIB_PATH = "${rocmPackages.rocm-device-libs}/amdgcn/bitcode";
  };

  cmakeFlags = [
    "-DCMAKE_BUILD_TYPE=Release"
    "-DRAD_WITH_HIP=ON"
    "-DRAD_WITH_FFMPEG=ON"
    "-DRAD_GPU_TARGETS=gfx1201"
    "-DCMAKE_HIP_COMPILER=${rocmPackages.llvm.clang}/bin/clang++"
    "-DCMAKE_HIP_FLAGS=--rocm-path=${rocmEnv}"
  ];

  postFixup = ''
    for bin in "$out"/bin/radiance "$out"/share/radiance/kernels/*.so; do
      if [ -f "$bin" ] && file "$bin" | grep -q ELF; then
        if ldd "$bin" 2>/dev/null | grep -q "not found"; then
          echo "Error: missing shared library in $bin" >&2
          ldd "$bin" >&2
          exit 1
        fi
      fi
    done
  '';

  meta = with lib; {
    description = "Standalone LLM inference engine with AMD RDNA4 (gfx1201) HIP kernels";
    homepage = "https://codeberg.org/StillDeadcode/radiance";
    platforms = [ "x86_64-linux" ];
  };
}
