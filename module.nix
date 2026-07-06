{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.programs.comfyui;
  comfyui-derivation = args:
    pkgs.callPackage ./comfyui args;

  finalSystemPackages =
    cfg.systemPackages
    ++ lib.optionals cfg.cuda.enable (with pkgs.cudaPackages; [
      cudatoolkit
    ])
    ++ lib.optionals cfg.rocm.enable (with pkgs.rocmPackages; [
      rocm-runtime
      clr
    ]);
in {
  options.programs.comfyui = {
    enable = lib.mkEnableOption "ComfyUI, a diffusion model GUI";

    cuda.enable = lib.mkEnableOption "Nvidia CUDA support (injects system libraries and installs CUDA PyTorch)";

    rocm.enable = lib.mkEnableOption "AMD ROCm support (injects system libraries and installs ROCm PyTorch)";

    intelGPU.enable = lib.mkEnableOption "Intel Arc GPU support (installs Intel XPU PyTorch)";

    manager.enable = lib.mkEnableOption "ComfyUI-Manager extension (installs custom nodes manager, enabled by default)" // {default = true;};

    systemPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [];
      example = lib.literalExpression "[ pkgs.x264 pkgs.x265 ]";
      description = ''
        Extra system packages to add to the ComfyUI FHS environment.
      '';
    };

    cliArgs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      example = ["--port 8188" "--listen 0.0.0.0"];
      description = ''
        CLI arguments to pass to main.py when running ComfyUI.
      '';
    };

    pipPackages = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      example = lib.literalExpression "[ \"diffusers\" \"transformers\" ]";
      description = ''
        PyPI packages to install into the mutable venv during first run.
      '';
    };

    dataDir = lib.mkOption {
      type = lib.types.str;
      default = "$" + "{XDG_DATA_HOME:-$HOME/.local/share}/ComfyUI";
      example = "$HOME/.local/share/ComfyUI";
      description = ''
        Base directory for ComfyUI data (models, custom_nodes, venv, etc.).
        Supports shell variable expansion at runtime.
      '';
    };

    package = lib.mkOption {
      type = lib.types.package;
      default = comfyui-derivation {
        systemPackages = finalSystemPackages;
        cudaSupport = cfg.cuda.enable;
        rocmSupport = cfg.rocm.enable;
        intelGPUSupport = cfg.intelGPU.enable;
        managerEnable = cfg.manager.enable;
        cliArgs = cfg.cliArgs;
        pipPackages = cfg.pipPackages;
        dataDir = cfg.dataDir;
      };
      defaultText = lib.literalExpression "comfyui-derivation { ... }";
      description = "The ComfyUI package to install.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [cfg.package];
  };
}
