{ ... }: {
  flake.modules.homeManager.tools =
    { config, pkgs, ... }:
    {
      home.packages = [

        # sound
        pkgs.pwvucontrol

        pkgs.awww

        # monitor script
        (pkgs.writeShellScriptBin "toggle-laptop-monitor" ''
          LAPTOP_MON=$(hyprctl monitors all | awk '/Monitor eDP/ {print $2}' | head -n 1)

          if [ -z "$LAPTOP_MON" ]; then
            exit 1
          fi

          # Check if it is currently active in the standard monitors list
          if hyprctl monitors | grep -q "$LAPTOP_MON"; then
            hyprctl keyword monitor "$LAPTOP_MON,disable"
          else
            hyprctl keyword monitor "$LAPTOP_MON,preferred,auto,1"
          fi
        '')

        # hyprland
        pkgs.bibata-cursors

        # font
        pkgs.nerd-fonts.fantasque-sans-mono

        # gui
        pkgs.networkmanagerapplet
        pkgs.vlc
      ];

      services.udiskie = {
        enable = true;
        automount = true;
        # Hyprland has no active tray.target; automount must not depend on it.
        tray = "never";
      };

      home.file."usb".source = config.lib.file.mkOutOfStoreSymlink "/run/media/${config.home.username}";

      programs.firefox = {
        enable = true;
        configPath = ".mozilla/firefox";
      };

    };
}
