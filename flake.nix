{
  description = "Reusable NixOS modules and personal systems";

  inputs = {
    nixpkgs = {
      url = "github:nixos/nixpkgs?ref=nixos-unstable";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-hardware = {
      url = "github:NixOS/nixos-hardware";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };

  outputs =
    inputs:
    let
      fleet = import ./lib/machines.nix {
        base = inputs.self.modules.nixos.base;
        standardDisk = ./common/disko/standard-nvme.nix;
      };
    in
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" ];
      flake.flakeModules.default = fleet;
      imports = [
        inputs.flake-parts.flakeModules.modules
        fleet
      ]
      ++ builtins.filter (inputs.nixpkgs.lib.hasSuffix ".nix") (
        inputs.nixpkgs.lib.filesystem.listFilesRecursive ./modules
      );
    };
}
