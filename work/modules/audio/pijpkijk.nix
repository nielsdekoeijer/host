{ inputs, config, ... }: {
  flake.modules.nixos.pijpkijk =
    { pkgs, lib, ... }:
    let
      pijpkijk = inputs.pijpkijk.packages.${pkgs.stdenv.hostPlatform.system}.default;
      discovery = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.show-products;

      pijpkijk-pick = pkgs.writeShellScriptBin "pijpkijk-pick" ''
        set -euo pipefail

        mapfile -t mdns_hosts < <(${lib.getExe discovery} --picker)

        entries=( "''${mdns_hosts[@]}" "Manual entry…" )

        choice=$(printf '%s\n' "''${entries[@]}" \
          | ${pkgs.wofi}/bin/wofi --dmenu --prompt pijpkijk)
        [ -z "''${choice:-}" ] && exit 0

        if [ "$choice" = "Manual entry…" ]; then
          # ask for an IP (wofi returns whatever you type)
          ip=$(: | ${pkgs.wofi}/bin/wofi --dmenu --prompt ip)
        else
          ip=$(printf '%s' "$choice" | ${pkgs.gnused}/bin/sed 's/.*| *//')
        fi
        [ -z "''${ip:-}" ] && exit 0

        socket_dir=$(mktemp -d -p /tmp pijpkijk.XXXXXX)
        ssh_pid=""
        cleanup() {
          [ -n "$ssh_pid" ] && kill "$ssh_pid" 2>/dev/null || true
          rm -rf "$socket_dir"
        }
        trap cleanup EXIT

        ${pkgs.openssh}/bin/ssh -nNT \
          -o StrictHostKeyChecking=accept-new \
          -L "$socket_dir/pipewire-0:/run/pipewire/pipewire-0" \
          "root@$ip" &
        ssh_pid=$!

        for _ in $(seq 1 50); do
          [ -S "$socket_dir/pipewire-0" ] && break
          sleep 0.1
        done

        PIPEWIRE_RUNTIME_DIR="$socket_dir" ${lib.getExe' pijpkijk "pijpkijk"}
      '';
    in
    {

      imports = [ config.flake.modules.nixos.discovery ];
      environment.systemPackages = [
        pijpkijk
        pijpkijk-pick
      ];
      home-manager.sharedModules = [
        {
          xdg.desktopEntries.pijpkijk-pick = {
            name = "pijpkijk (pick device)";
            comment = "Browse B&O products and open the remote PipeWire graph";
            exec = "pijpkijk-pick";
            terminal = false;
            categories = [
              "Audio"
              "Utility"
            ];
          };
        }
      ];
    };
}
