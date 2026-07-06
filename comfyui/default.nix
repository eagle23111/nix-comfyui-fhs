{
  lib,
  fetchFromGitHub,
  python313,
  writeShellScriptBin,
  buildFHSEnv,
  systemPackages ? [],
  cudaSupport ? false,
  rocmSupport ? false,
  intelGPUSupport ? false,
  managerEnable ? true,
  cliArgs ? [],
  pipPackages ? [],
  dataDir ? "$" + "{XDG_DATA_HOME:-$HOME/.local/share}/ComfyUI",
}: let
  version = "0.27.0";

  comfyui-src = fetchFromGitHub {
    owner = "Comfy-Org";
    repo = "ComfyUI";
    rev = "v${version}";
    sha256 = "1iz6n0m66rvj3vx5dn5aazhkyja27qj91xgx0bci7hhbz75la0hi";
  };

  python-with-packages = python313.withPackages (ps:
    with ps;
      [
        pip
        virtualenv
        setuptools
        wheel
        requests
      ]);

  wrapper-script = writeShellScriptBin "comfyui-wrapper" ''
    set -e

    ${lib.concatStringsSep "\n" (map (arg: "EXTRA_ARGS+=\"${arg}\"") cliArgs)}
    ${
      if managerEnable
      then ''EXTRA_ARGS+="--enable-manager"''
      else ""
    }

    DATA_DIR="${dataDir}"
    VENV_DIR="$DATA_DIR/venv"
    CUSTOM_NODES_DIR="$DATA_DIR/custom_nodes"

    mkdir -p "$DATA_DIR"/{models,custom_nodes,input,output,temp,user}

    if [ ! -d "$VENV_DIR" ]; then
        echo "First run: Creating mutable venv at $VENV_DIR..."
        ${python-with-packages}/bin/virtualenv "$VENV_DIR"

        source "$VENV_DIR/bin/activate"

        pip install --upgrade pip
        pip install -r ${comfyui-src}/requirements.txt
        pip install PyOpenGL PyOpenGL-accelerate matrix-nio

    ${
      if lib.length pipPackages > 0
      then lib.concatStringsSep "\n" (map (dep: "pip install ${dep}") pipPackages)
      else ""
    }

        if [ "${
      if cudaSupport
      then "1"
      else "0"
    }" = "1" ]; then
            echo "CUDA support enabled. Installing PyTorch with CUDA 13.0..."
            pip install torch torchvision torchaudio --extra-index-url https://download.pytorch.org/whl/cu130
        elif [ "${
      if rocmSupport
      then "1"
      else "0"
    }" = "1" ]; then
            echo "ROCm support enabled. Installing PyTorch with ROCm 7.2..."
            pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/rocm7.2
        elif [ "${
      if intelGPUSupport
      then "1"
      else "0"
    }" = "1" ]; then
            echo "Intel GPU support enabled. Installing PyTorch with XPU..."
            pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/xpu
        fi

    fi

    source "$VENV_DIR/bin/activate"

    export COMFYUI_MODEL_PATH="$DATA_DIR/models"

    # Disable system cuDNN to avoid CUDNN_STATUS_SUBLIBRARY_VERSION_MISMATCH
    export PYTORCH_CUDA_ENABLE_CUDNN=0

    if [ "${
      if managerEnable
      then "1"
      else "0"
    }" = "1" ] && ! pip show comfyui_manager >/dev/null 2>&1; then
        echo "ComfyUI-Manager not found. Installing from manager_requirements.txt..."
        pip install --no-cache-dir -r ${comfyui-src}/manager_requirements.txt
    fi

    exec python3 ${comfyui-src}/main.py --base-directory "$DATA_DIR" --database-url "sqlite:///$DATA_DIR/user/comfyui.db" $EXTRA_ARGS "$@"
  '';
in
  buildFHSEnv {
    name = "comfyui-fhs";
    runScript = "${wrapper-script}/bin/comfyui-wrapper";

    targetPkgs = {
      gitMinimal,
      gcc,
      glibc,
      zlib,
      libffi,
      openssl,
      glib,
      ffmpeg,
      libGL,
      libX11,
      libxext,
      libxcb,
      ...
    }:
      [
        python-with-packages
        gitMinimal
        gcc
        gcc.cc.lib
        glibc
        glibc.dev
        zlib
        zlib.dev
        libffi
        libffi.dev
        openssl
        openssl.dev
        glib
        ffmpeg
        libGL
        libX11
        libxext
        libxcb
      ]
      ++ systemPackages;
  }
