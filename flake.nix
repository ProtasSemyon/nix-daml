{
  description = "DAML Assistant - Nix package and overlay";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    {
      self,
      nixpkgs,
      flake-utils,
    }:
    let
      overlay = final: prev: {
        daml = final.callPackage ./daml.nix { };
      };

      supportedSystems = [
        "x86_64-linux"
      ];
    in
    {
      overlays.default = overlay;
      overlays.daml = overlay;
    }
    // flake-utils.lib.eachSystem supportedSystems (
      system:
      let
        pkgs = import nixpkgs {
          inherit system;
          overlays = [ overlay ];
        };
      in
      {
        # Expose daml as a package
        packages = {
          default = pkgs.daml;
          daml = pkgs.daml;
        };

        # Development shell with daml available
        devShells.default = pkgs.mkShell {
          packages = [ pkgs.daml ];
        };

        # Allow `nix run` to execute dpm
        apps.default = flake-utils.lib.mkApp {
          drv = pkgs.daml;
        };
      }
    );
}
