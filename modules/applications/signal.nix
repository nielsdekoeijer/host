{ ... }:
{
  flake.modules.nixos.signal = {
    home-manager.sharedModules = [
      (
        { pkgs, ... }:
        {
          home.packages = [ pkgs.signal-desktop ];
        }
      )
    ];
  };
}
