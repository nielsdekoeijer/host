{ inputs, ... }: {
  flake.modules.nixos.cimple.home-manager.sharedModules = [
    ({ pkgs, ... }: {
      home.packages = [
        inputs.cimple.packages.${pkgs.stdenv.hostPlatform.system}.default
        inputs.cimple-fill.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    })
  ];
}
