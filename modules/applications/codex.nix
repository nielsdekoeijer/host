{ ... }:
let
  assistant = import ../../lib/assistant.nix;
in
{
  flake.modules.nixos.codex = assistant "codex" "codex";
}
