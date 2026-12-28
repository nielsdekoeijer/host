{ config, ... }: {
  machines.basic = { };
  perSystem = { ... }: {
    packages.default = config.flake.nixosConfigurations.basic.config.system.build.toplevel;
  };
}
