{ config, ... }: {
  flake.modules.nixos.personal = {
    imports = with config.flake.modules.nixos; [
      laptop
      codex
      antigravity
      vibe
      devTypst
      nextcloud
      mail
      keepassxc
      signal
    ];
    home-manager.sharedModules = [
      {
        wayland.windowManager.hyprland.settings.exec-once = [ "[workspace 2 silent] firefox" ];
      }
    ];
  };
}
