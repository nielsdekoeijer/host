{ config, ... }: {
  machines.laptop = {
    modules = with config.flake.modules.nixos; [
      personal
      nvidia
      gaming
      devCpp
      devPython
      {
        home-manager.sharedModules = [
          {
            wayland.windowManager.hyprland.settings = {
              monitor = [
                "eDP-2,preferred,0x0,1.6"
                "eDP-4,1920x1080@165.00,auto,1"
              ];
              misc.vrr = 0;
            };
          }
        ];
        hardware.nvidia.prime = {
          offload = {
            enable = true;
            enableOffloadCmd = true;
          };
          amdgpuBusId = "PCI:5:0:0";
          nvidiaBusId = "PCI:1:0:0";
        };
        laptop.swapGiB = 16;
      }
    ];
  };
}
