{ ... }:
{
  flake.modules.nixos.nextcloud = {
    programs.fuse.userAllowOther = true;

    home-manager.sharedModules = [
      (
        { config, pkgs, ... }:
        let
          mountPoint = "${config.home.homeDirectory}/cloud";
          secretDir = "${config.xdg.configHome}/secrets";
          passwordFile = "${secretDir}/nextcloud-password";
          userFile = "${secretDir}/nextcloud-user";
          mountScript = pkgs.writeShellScript "nextcloud-mount" ''
            set -eu
            mkdir -p ${mountPoint}
            if [ -r ${userFile} ]; then
              user="$(${pkgs.coreutils}/bin/head -n1 ${userFile} | ${pkgs.coreutils}/bin/tr -d '\r\n')"
            else
              user="${config.home.username}"
            fi
            RCLONE_WEBDAV_PASS="$(${pkgs.coreutils}/bin/head -n1 ${passwordFile} | ${pkgs.coreutils}/bin/tr -d '\r\n' | ${pkgs.rclone}/bin/rclone obscure -)"
            export RCLONE_WEBDAV_PASS
            exec ${pkgs.rclone}/bin/rclone mount ":webdav:" ${mountPoint} \
              --webdav-url="https://cloud.koeijer.nl/remote.php/dav/files/''${user}/" \
              --webdav-vendor=nextcloud \
              --webdav-user="$user" \
              --vfs-cache-mode=full \
              --vfs-cache-max-size=5G \
              --vfs-cache-max-age=72h \
              --vfs-read-ahead=64M \
              --vfs-fast-fingerprint \
              --dir-cache-time=30m \
              --poll-interval=1m
          '';
        in
        {
          home.packages = [ pkgs.rclone ];

          systemd.user.services.nextcloud-mount = {
            Unit = {
              Description = "Mount Nextcloud WebDAV (cloud.koeijer.nl)";
              After = [ "network-online.target" ];
              Wants = [ "network-online.target" ];
              ConditionPathExists = passwordFile;
            };
            Service = {
              Type = "notify";
              Environment = [ "PATH=/run/wrappers/bin:/run/current-system/sw/bin" ];
              ExecStart = "${mountScript}";
              ExecStop = "/run/wrappers/bin/fusermount3 -uz ${mountPoint}";
              Restart = "on-failure";
              RestartSec = "15s";
            };
            Install.WantedBy = [ "default.target" ];
          };
        }
      )
    ];
  };
}
