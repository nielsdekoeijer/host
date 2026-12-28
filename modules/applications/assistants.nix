{ ... }:
let
  # The locked package works on first login and offline. Only the CLI is
  # refreshed, under the logged-in user, without mutating the system profile.
  assistant = name: package: {
    home-manager.sharedModules = [
      (
        { pkgs, ... }:
        let
          state = "nix-assistants/${name}";
          refresh = pkgs.writeShellScript "refresh-${name}" ''
            set -eu
            dir="''${XDG_STATE_HOME:-$HOME/.local/state}/${state}"
            mkdir -p "$dir"
            exec nix build --refresh --impure --out-link "$dir/current" \
              "github:NixOS/nixpkgs/nixos-unstable#${package}"
          '';
        in
        {
          home.packages = [
            (pkgs.writeShellScriptBin name ''
              current="''${XDG_STATE_HOME:-$HOME/.local/state}/${state}/current/bin/${name}"
              if [ -x "$current" ]; then
                exec "$current" "$@"
              fi
              exec ${pkgs.${package}}/bin/${name} "$@"
            '')
          ];
          systemd.user.services."refresh-${name}" = {
            Unit.Description = "Update ${name} from nixos-unstable";
            Service = {
              Type = "oneshot";
              ExecStart = refresh;
              Environment = [
                "NIXPKGS_ALLOW_UNFREE=1"
                "PATH=/run/current-system/sw/bin"
              ];
            };
          };
          systemd.user.timers."refresh-${name}" = {
            Unit.Description = "Daily ${name} update";
            Timer = {
              OnCalendar = "daily";
              OnStartupSec = "5min";
              RandomizedDelaySec = "10min";
              Persistent = true;
            };
            Install.WantedBy = [ "timers.target" ];
          };
        }
      )
    ];
  };
in
{
  flake.modules.nixos = {
    antigravity = assistant "agy" "antigravity-cli";
    codex = assistant "codex" "codex";
    claude = assistant "claude" "claude-code";
  };
}
