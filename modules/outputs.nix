{ inputs, config, ... }: {
  flake.nixosConfigurations.installer = import ../lib/mkISO.nix { inherit (inputs) nixpkgs disko; } {
    system = "x86_64-linux";
    extraModules = [ ../common/iso/installer.nix ];
  };
  perSystem = { ... }: {
    packages.default = config.flake.nixosConfigurations.basic.config.system.build.toplevel;
    packages.iso = config.flake.nixosConfigurations.installer.config.system.build.isoImage;
  };
}
