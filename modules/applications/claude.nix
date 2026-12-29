{ ... }:
let
  assistant = import ../../lib/assistant.nix;
in
{
  flake.modules.nixos.claude = assistant "claude" "claude-code";
}
