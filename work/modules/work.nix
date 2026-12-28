{ inputs, ... }: {
  flake.modules.nixos.work = { pkgs, ... }: {
    imports = [
      inputs.base.modules.nixos.laptop
      inputs.base.modules.nixos.devCpp
      inputs.base.modules.nixos.devPython
      inputs.base.modules.nixos.claude
    ];
    home-manager.sharedModules = [
      ({ pkgs, lib, ... }: {
        programs.git.includes = [
          {
            condition = "gitdir:~/repositories/work/";
            contents = {
              user = {
                name = "Niels de Koeijer";
                email = "NEMK@bang-olufsen.dk";
              };
              core = {
                sshCommand = "ssh -i ~/.ssh/work";
              };
            };
          }
        ];
        home.packages = [
          (lib.hiPrio (
            pkgs.writeShellScriptBin "clangd" ''
              args=()
              if [ -n "''${CLANGD_QUERY_DRIVER-}" ]; then
                args+=("--query-driver=''${CLANGD_QUERY_DRIVER}")
              fi
              exec ${pkgs.llvmPackages_21.clang-unwrapped}/bin/clangd "''${args[@]}" "$@"
            ''
          ))

          pkgs.qpwgraph
          pkgs.antigravity-cli
          pkgs.perf
          pkgs.croc
        ];
      })
    ];
    virtualisation.docker.rootless = {
      enable = true;
      setSocketVariable = true;
    };
    boot.kernelModules = [
      "cp210x"
      "ftdi_sio"
      "ch341"
    ];
    # nix-ld libraries for precompiled binaries
    programs.nix-ld.libraries = with pkgs; [ stdenv.cc.cc ];

    # dev firewall ports
    networking.firewall.allowedTCPPorts = [
      8000
      9190
    ];

    # avahi (mDNS service discovery)
    services.avahi = {
      enable = true;
      publish.enable = true;
      publish.addresses = true;
    };

    # work-specific system packages
    environment.systemPackages = [
      pkgs.avahi
      (pkgs.writeShellScriptBin "show-products" ''
        ${pkgs.avahi}/bin/avahi-browse -rtp _bangolufsen._tcp \
          | ${pkgs.gawk}/bin/awk -F';' '/^=/ && !seen[$4,$8]++ {print $4, $8}'
      '')
    ];
  };
}
