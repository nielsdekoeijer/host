{ ... }:
{
  flake.modules.nixos.keepassxc = {
    home-manager.sharedModules = [
      (
        { pkgs, ... }:
        {
          # Keep KeePassXC's GUI config writable instead of managing keepassxc.ini read-only.
          home.packages = [ pkgs.keepassxc ];
          programs.firefox.nativeMessagingHosts = [ pkgs.keepassxc ];
        }
      )
    ];
  };
}
