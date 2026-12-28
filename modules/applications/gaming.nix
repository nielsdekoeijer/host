{ ... }: {
  flake.modules.nixos.gaming = { pkgs, ... }: {
    home-manager.sharedModules = [ { home.packages = [ pkgs.discord ]; } ];
    programs.steam = {
      enable = true;
      extraCompatPackages = [ pkgs.proton-ge-bin ];
      remotePlay.openFirewall = true;
      dedicatedServer.openFirewall = true;
      localNetworkGameTransfers.openFirewall = true;
    };
  };
}
