{ inputs, config, ... }:
let
  m = config.flake.modules.nixos;
in
{
  machines.bogo = {
    modules = with m; [
      work
      inputs.base.modules.nixos.nvidia
      intune
      mozart-netboot
      beoguard
      pijpkijk
      openconnect
      cimple
      ({ config, pkgs, ... }: {
        boot.binfmt.emulatedSystems = [ "aarch64-linux" ];

        boot.extraModulePackages = [ config.boot.kernelPackages.v4l2loopback ];
        boot.kernelModules = [ "v4l2loopback" ];
        boot.extraModprobeConfig = ''
          options v4l2loopback devices=1 video_nr=10 card_label=EmotiGuy exclusive_caps=1
        '';

        services.mozart-netboot = {
          enable = true;
          user = "niels";
        };

        bogo.intune.enable = true;

        laptop.swapGiB = 32;

        home-manager.sharedModules = [
          ({ pkgs, ... }: {
            home.packages = [
              pkgs.uv
              pkgs.gh
              pkgs.gdb
              pkgs.liburing
            ];

            # monitor at work
            wayland.windowManager.hyprland.extraConfig = ''
              monitor=eDP-1,preferred,auto,1
              monitor=DP-8,preferred,auto,1

              exec-once = [workspace 9 silent] microsoft-edge
              exec-once = [workspace 8 silent] firefox
            '';
          })
        ];
      })
    ];
  };
}
