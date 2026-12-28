{ config, ... }: {
  flake.modules.nixos.desktop = {
    home-manager.sharedModules = with config.flake.modules.homeManager; [
      tools
      grab
      ghostty
      hyprland
      waybar
      wofi
    ];
    imports = [ config.flake.modules.nixos.screenLock ];

    # bluetooth
    hardware.bluetooth.enable = true;
    services.blueman.enable = true;

    # removable storage (user-session automount is configured in Home Manager)
    services.udisks2.enable = true;

    # audio
    services.pipewire = {
      enable = true;
      pulse.enable = true;
    };

    # touchpad
    services.libinput.enable = true;

    # display manager + hyprland
    services.displayManager.gdm.enable = true;
    services.displayManager.defaultSession = "hyprland";
    programs.hyprland.enable = true;
    environment.sessionVariables.NIXOS_OZONE_WL = "1";

  };
}
