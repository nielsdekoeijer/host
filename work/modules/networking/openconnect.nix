{ inputs, ... }: {
  flake.modules.nixos.openconnect = {
    home-manager.sharedModules = [
      (
        { pkgs, ... }:
        let
          openconnect-sso =
            inputs.openconnect-sso.packages.${pkgs.stdenv.hostPlatform.system}.openconnect-sso;
          openconnect-sso-qtwayland =
            inputs.nixpkgs-openconnect-sso.legacyPackages.${pkgs.stdenv.hostPlatform.system}.qt6.qtwayland;
          openconnect-sso-wayland = pkgs.symlinkJoin {
            name = "openconnect-sso-wayland";
            paths = [ openconnect-sso ];
            nativeBuildInputs = [ pkgs.makeWrapper ];
            postBuild = ''
              wrapProgram $out/bin/openconnect-sso \
                --set QT_QUICK_BACKEND software \
                --set QT_QPA_PLATFORM wayland \
                --prefix QT_PLUGIN_PATH : "${openconnect-sso-qtwayland}/lib/qt-6/plugins"
            '';
          };
        in
        {
          home.packages = [ openconnect-sso-wayland ];
        }
      )
    ];
  };
}
