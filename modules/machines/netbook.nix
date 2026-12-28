{ config, inputs, ... }: {
  machines.netbook = {
    device = "/dev/disk/by-id/nvme-SK_hynix_BC501_HFM256GDJTNG-8310A_FJ87Q428410207D62";
    legacyEspSize = "1G";
    modules = [
      config.flake.modules.nixos.personal
      inputs.nixos-hardware.nixosModules.common-cpu-intel-cpu-only
      ({ pkgs, ... }: {
        # Whiskey Lake uses the media driver without the legacy Intel OpenCL stack.
        hardware.graphics.extraPackages = [ pkgs.intel-media-driver ];
        laptop.swapGiB = 24;
        home-manager.sharedModules = [
          {
            wayland.windowManager.hyprland.settings.monitor = [
              "eDP-1,preferred,auto,1"
              ",preferred,auto,1"
            ];
          }
        ];
      })
    ];
  };
}
