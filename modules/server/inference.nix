{ self, lib, pkgs, ... }:

let
  radiancePkg = self.packages.${pkgs.stdenv.hostPlatform.system}.radiance;

  mkRocmWrapper =
    binName:
    pkgs.writeShellScriptBin "${binName}-rocm" ''
      exec ${pkgs.llama-cpp-rocm}/bin/${binName} "$@"
    '';

  vllmSetup = pkgs.writeShellApplication {
    name = "taichi-vllm-setup";
    runtimeInputs = with pkgs; [
      coreutils
      uv
    ];
    text = ''
      VLLM_PREFIX="''${VLLM_PREFIX:-$HOME/opt/vllm}"
      VENV="$VLLM_PREFIX/runtime"
      WHEEL="https://wheels.vllm.ai/rocm/647a76866b4559a74e27d1c6b55fbffe85c07ce4/rocm100-wheels/vllm-0.34.0rc1.dev1133%2Bg647a76866.rocm100-cp314-cp314-manylinux_2_34_x86_64.whl"
      INDEX="https://wheels.vllm.ai/rocm/nightly/rocm100"

      mkdir -p "$VLLM_PREFIX"
      uv venv --clear "$VENV" --python 3.14 --seed --managed-python
      uv pip install --python "$VENV/bin/python" \
        "$WHEEL" \
        --extra-index-url "$INDEX"
      echo "Installed ROCm 10.0 vLLM environment into $VENV"
    '';
  };
in
{
  environment.systemPackages =
    [
      radiancePkg
      vllmSetup
    ]
    ++ (with pkgs; [
      llama-swap
      llama-cpp-vulkan

      # Inference & GPU build dependencies
      ffmpeg
      openmpi
      openblas
      shaderc
      spirv-headers
      vulkan-headers
      python314
      python314Packages.huggingface-hub
      uv
    ])
    ++ map mkRocmWrapper [
      "llama-server"
      "llama-cli"
      "llama-bench"
    ];

  systemd.tmpfiles.rules = [
    "L+ /opt/llama.cpp-vulkan - - - - ${pkgs.llama-cpp-vulkan}"
    "L+ /opt/llama.cpp-rocm - - - - ${pkgs.llama-cpp-rocm}"
    "L+ /opt/radiance - - - - ${radiancePkg}"
  ];

  # Allow unpatched wheels, uv managed Pythons, smolvm, and ~/opt binaries in /home
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc
      zlib
      zstd
      bzip2
      xz
      openssl
      curl
      libffi
      sqlite
      ncurses
      readline
      libxml2
      expat
      glib
      icu
      krb5
      libdrm
      numactl
      elfutils
      libglvnd
      vulkan-loader
      ffmpeg
      openmpi
      rocmPackages.clr
      rocmPackages.rocm-runtime
      rocmPackages.rocm-comgr
      rocmPackages.rocprofiler-register
    ];
  };
}
