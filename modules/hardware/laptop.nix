{ config, inputs, ... }:
let
  desktop = config.flake.modules.nixos.desktop;
in
{
  flake.modules.nixos.laptop =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      imports = [
        desktop
        inputs.nixos-hardware.nixosModules.common-pc-laptop
        inputs.nixos-hardware.nixosModules.common-pc-ssd
      ];
      options.laptop.swapGiB = lib.mkOption {
        type = lib.types.ints.unsigned;
        default = 0;
        description = "Size of the swap file in GiB. Zero disables it.";
      };
      options.laptop.chargeLimit = lib.mkOption {
        type = lib.types.nullOr (lib.types.ints.between 1 100);
        default = 80;
        description = "Stop charging at this percentage on supported batteries. Set null for firmware defaults.";
      };
      config = {
        swapDevices = lib.optional (config.laptop.swapGiB > 0) {
          device = "/var/lib/swapfile";
          size = config.laptop.swapGiB * 1024;
        };
        services = {
          power-profiles-daemon.enable = true;
          fwupd.enable = true;
          upower.enable = true;
          udev.extraRules = lib.mkIf (config.laptop.chargeLimit != null) ''
            ACTION=="add", SUBSYSTEM=="power_supply", ATTR{type}=="Battery", TEST=="charge_control_end_threshold", ATTR{charge_control_end_threshold}="${toString config.laptop.chargeLimit}"
          '';
        };
        environment.systemPackages = [ pkgs.brightnessctl ];
      };
    };
}
