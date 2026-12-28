{ base, standardDisk }:
{
  config,
  lib,
  inputs,
  ...
}:
let
  # The selector identifies the disk layout. Networking keeps the same name.
  variants = lib.concatMapAttrs (
    name: machine:
    let
      variant = encrypted: {
        inherit machine;
        output = machine.hostName + lib.optionalString encrypted "-encrypted";
        layout =
          if machine.disk != null then
            machine.disk
          else
            import standardDisk {
              inherit encrypted;
              inherit (machine) device legacyEspSize;
            };
      };
    in
    {
      ${name} = variant false;
    }
    // lib.optionalAttrs (machine.disk == null) { "${name}-encrypted" = variant true; }
  ) config.machines;
in
{
  options.machines = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule (
        { name, ... }: {
          options = {
            hostName = lib.mkOption {
              type = lib.types.str;
              default = name;
            };
            disk = lib.mkOption {
              type = lib.types.nullOr lib.types.deferredModule;
              default = null;
              description = "Custom storage module replacing the standard NVMe layouts.";
            };
            device = lib.mkOption {
              type = lib.types.str;
              default = "/dev/nvme0n1";
            };
            legacyEspSize = lib.mkOption {
              type = lib.types.str;
              default = "100M";
            };
            modules = lib.mkOption {
              type = lib.types.listOf lib.types.deferredModule;
              default = [ ];
            };
          };
        }
      )
    );
  };
  config = {
    flake.targets = lib.mapAttrs (_: variant: variant.output) variants;
    flake.nixosConfigurations = lib.mapAttrs' (
      target:
      {
        machine,
        layout,
        output,
      }:
      lib.nameValuePair output (
        inputs.nixpkgs.lib.nixosSystem {
          system = "x86_64-linux";
          modules = [
            base
            layout
            {
              networking.hostName = machine.hostName;
              environment.etc."nixos-target".text = target;
              environment.systemPackages = [ inputs.self.packages.x86_64-linux.switch ];
            }
          ]
          ++ machine.modules;
        }
      )
    ) variants;
    perSystem = { pkgs, ... }: {
      formatter = pkgs.nixfmt;
      packages.nvd = pkgs.nvd;
      # nixos-anywhere prepends its own SSH options. OpenSSH keeps the first
      # value, so --ssh-option alone cannot protect an uploaded LUKS secret.
      packages.nixos-anywhere = pkgs.nixos-anywhere.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace src/nixos-anywhere.sh \
            --replace-fail '"-o" "UserKnownHostsFile=/dev/null" "-o" "StrictHostKeyChecking=no"' \
                           '"-o" "StrictHostKeyChecking=yes"'
        '';
      });
      packages.switch = pkgs.callPackage ../packages/switch/package.nix { };
      packages.grab = pkgs.callPackage ../packages/grab/package.nix { };
      checks = import ../tests/checks.nix {
        inherit lib pkgs;
        source = inputs.self.outPath;
      };
    };
  };
}
