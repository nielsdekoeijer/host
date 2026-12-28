{
  lib,
  pkgs,
  source,
}:
{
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
        # Allow dotted NixOS assignments.
        deadnix --fail "$src"
        echo 'disabled = ["empty_pattern", "repeated_keys", "manual_inherit_from"]' > statix.toml
        statix check --config statix.toml "$src"
        touch "$out"
      '';
}
