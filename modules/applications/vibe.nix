{ ... }:
let
  assistant = import ../../lib/assistant.nix;
in
{
  flake.modules.nixos.vibe = {
    imports = [ (assistant "vibe" "mistral-vibe") ];
    nixpkgs.overlays = [
      (_: prev: {
        mistral-vibe = prev.mistral-vibe.overridePythonAttrs {
          doCheck = false;
          doInstallCheck = false;
        };
      })
    ];
  };
}
