{ inputs, ... }: {
  flake.modules.homeManager.grab = { pkgs, ... }: {
    home.packages = [ inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.grab ];

    wayland.windowManager.hyprland.settings.bind = [
      ", Print, exec, grab shot"
      "$mod SHIFT, S, exec, grab shot"
      "SHIFT, Print, exec, grab record"
      "$mod SHIFT, R, exec, grab record"
    ];
  };
}
