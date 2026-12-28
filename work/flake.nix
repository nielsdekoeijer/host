{
  description = "Work systems";
  inputs = {
    base.url = "path:..";
    nixpkgs.follows = "base/nixpkgs";
    flake-parts.follows = "base/flake-parts";
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    pijpkijk = {
      url = "github:nielsdekoeijer/pijpkijk";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    cimple = {
      url = "git+ssh://git@github.com/nielsdekoeijer/cimple.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    cimple-fill = {
      url = "git+ssh://git@github.com/nielsdekoeijer/cimple-fill.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixpkgs-openconnect-sso.url = "github:nixos/nixpkgs/46397778ef1f73414b03ed553a3368f0e7e33c2f";

    openconnect-sso = {
      url = "github:jcszymansk/openconnect-sso";
      inputs.nixpkgs.follows = "nixpkgs-openconnect-sso";
    };
  };
  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" ];
      imports = [
        inputs.flake-parts.flakeModules.modules
        inputs.base.flakeModules.default
      ]
      ++ builtins.filter (inputs.nixpkgs.lib.hasSuffix ".nix") (
        inputs.nixpkgs.lib.filesystem.listFilesRecursive ./modules
      );
    };
}
