{
  description = "ComfyUI packaged with a mutable venv";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = {
    self,
    nixpkgs,
  }: let
    linuxSystems = ["x86_64-linux" "aarch64-linux"];
    # supportedSystems = linuxSystems ++ ["aarch64-darwin"];
    supportedSystems = linuxSystems;

    forAllSystems = f:
      nixpkgs.lib.genAttrs supportedSystems (
        system: f nixpkgs.legacyPackages.${system}
      );
  in {
    nixosModules.default = import ./module.nix;

    overlays.default = final: prev: {
      comfyui = final.callPackage ./comfyui {};
    };

    packages = forAllSystems (pkgs: {
      default = pkgs.callPackage ./comfyui {};
    });

    apps = forAllSystems (pkgs: let
      comfyui-pkg = pkgs.callPackage ./comfyui {};
    in {
      default = {
        type = "app";
        program = pkgs.lib.getExe comfyui-pkg;
      };
    });
  };
}
