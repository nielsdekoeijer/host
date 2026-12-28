{ ... }: {
  flake.modules.nixos.screenLock = {
    security.pam.services.hyprlock = { };
    home-manager.sharedModules = [
      {
        programs.hyprlock = {
          enable = true;
          settings = {
            background = [ { color = "rgb(211c2f)"; } ];
            input-field = [
              {
                size = "280, 50";
                fade_on_empty = false;
                dots_center = true;
                outer_color = "rgb(be9af7)";
                inner_color = "rgb(3f4060)";
                font_color = "rgb(e7d3fb)";
                outline_thickness = 2;
              }
            ];
          };
        };

        services.hypridle = {
          enable = true;
          settings = {
            general = {
              lock_cmd = "hyprlock";
              before_sleep_cmd = "loginctl lock-session";
              inhibit_sleep = 3; # Wait for the compositor to acknowledge the lock.
              after_sleep_cmd = "hyprctl dispatch dpms on";
            };
            listener = [
              {
                timeout = 300;
                on-timeout = "loginctl lock-session";
              }
              {
                timeout = 600;
                on-timeout = "hyprctl dispatch dpms off";
                on-resume = "hyprctl dispatch dpms on";
              }
            ];
          };
        };

        wayland.windowManager.hyprland.settings.bind = [
          "$mod CTRL, L, exec, loginctl lock-session"
        ];
      }
    ];
  };
}
