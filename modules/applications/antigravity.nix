{ ... }:
let
  assistant = import ../../lib/assistant.nix;
in
{
  flake.modules.nixos.antigravity = {
    imports = [ (assistant "agy" "antigravity-cli") ];
    home-manager.sharedModules = [
      (
        { config, pkgs, ... }:
        {
          # Antigravity's built-in /browser subagent launches chrome-devtools-mcp
          # via npx and auto-connects through ~/.config/google-chrome/DevToolsActivePort
          # (created when enabling chrome://inspect/#remote-debugging in Chromium).
          # Do not pass --remote-debugging-port here: Chromium 155 binds [::1]:9222
          # without writing DevToolsActivePort, which prevents --autoConnect.
          home.packages = [ pkgs.nodejs ];
          programs.chromium.enable = true;
          xdg.configFile."google-chrome".source =
            config.lib.file.mkOutOfStoreSymlink "${config.xdg.configHome}/chromium";
        }
      )
    ];
  };
}
