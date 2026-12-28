{
  lib,
  pkgs,
  source,
}:
{
  # Reuse the base CLI suite when checking a downstream flake.
  switch =
    pkgs.runCommand "switch-tests"
      {
        nativeBuildInputs = [
          pkgs.jq
          pkgs.util-linux
          pkgs.shellcheck
          pkgs.mkpasswd
        ];
      }
      ''
        mkdir tests work
        cp ${../packages/switch/switch.sh} switch
        cp ${./switch.sh} tests/switch.sh
        chmod +x switch
        shellcheck switch tests/switch.sh
        patchShebangs switch
        export SHELL=${pkgs.runtimeShell}
        bash tests/switch.sh
        touch "$out"
      '';

  nix =
    pkgs.runCommand "nix-source-checks"
      {
        nativeBuildInputs = [
          pkgs.nixfmt
          pkgs.statix
          pkgs.deadnix
        ];
        src = lib.cleanSourceWith {
          src = source;
          filter =
            path: type:
            (type == "directory" && path != "${source}/work")
            || (type == "regular" && lib.hasSuffix ".nix" path);
        };
      }
      ''
        find "$src" -type f -name '*.nix' -exec nixfmt --check {} +
        # Keep module argument signatures and dotted NixOS assignments stylistic.
        deadnix --fail --no-lambda-arg --no-lambda-pattern-names "$src"
        echo 'disabled = ["empty_pattern", "repeated_keys", "manual_inherit_from"]' > statix.toml
        statix check --config statix.toml "$src"
        touch "$out"
      '';
}
