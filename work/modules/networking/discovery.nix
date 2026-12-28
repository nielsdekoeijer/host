{ inputs, ... }: {
  perSystem = { pkgs, ... }: {
    packages.show-products = pkgs.callPackage ../../packages/show-products/package.nix { };
  };

  flake.modules.nixos.discovery = { pkgs, ... }: {
    services.avahi.enable = true;
    environment.systemPackages = [
      inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.show-products
    ];
  };
}
