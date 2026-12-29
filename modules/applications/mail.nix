{ ... }:
{
  flake.modules.nixos.mail = {
    home-manager.sharedModules = [
      (
        { config, pkgs, ... }:
        let
          passwordFile = "${config.xdg.configHome}/secrets/mail-password";
          mailcap = pkgs.writeText "neomutt-mailcap" ''
            text/html; ${pkgs.w3m}/bin/w3m -I %{charset} -T text/html -dump; copiousoutput;
          '';
        in
        {
          home.packages = [
            pkgs.w3m
            pkgs.urlscan
          ];

          accounts.email = {
            maildirBasePath = "Mail";
            accounts.koeijer = {
              primary = true;
              address = "niels@koeijer.nl";
              userName = "niels@koeijer.nl";
              realName = "Niels de Koeijer";
              passwordCommand = "${pkgs.coreutils}/bin/head -n1 ${passwordFile}";

              imap = {
                host = "mail.your-server.de";
                port = 993;
                tls.enable = true;
              };
              smtp = {
                host = "mail.your-server.de";
                port = 465;
                tls = {
                  enable = true;
                  useStartTls = false;
                };
              };

              folders = {
                inbox = "INBOX";
                sent = "Sent";
                drafts = "Drafts";
                trash = "Trash";
              };

              mbsync = {
                enable = true;
                create = "both";
                expunge = "both";
                remove = "both";
              };
              msmtp.enable = true;
              notmuch.enable = true;
              neomutt = {
                enable = true;
                mailboxName = "Inbox";
                extraMailboxes = [
                  "Sent"
                  "Drafts"
                  "Trash"
                  "Junk"
                ];
              };
            };
          };

          programs.mbsync.enable = true;
          services.mbsync = {
            enable = true;
            frequency = "*:0/5";
            postExec = "${pkgs.notmuch}/bin/notmuch new";
          };
          systemd.user.services.mbsync.Unit.ConditionPathExists = passwordFile;

          programs.msmtp.enable = true;
          programs.notmuch.enable = true;

          programs.neomutt = {
            enable = true;
            vimKeys = true;
            editor = "nvim";
            sort = "reverse-threads";
            sidebar = {
              enable = true;
              width = 24;
              format = "%B%?F? [%F]?%* %?N?%N/?%S";
            };
            settings = {
              sort_aux = "last-date-received";
              mailcap_path = "${mailcap}";
              mark_old = "no";
              fast_reply = "yes";
              include = "yes";
              rfc2047_parameters = "yes";
              mail_check_stats = "yes";
            };
            extraConfig = ''
              auto_view text/html
              alternative_order text/plain text/enriched text/html

              macro index,pager \cb "<pipe-message>${pkgs.urlscan}/bin/urlscan<Enter>" "extract URLs with urlscan"
              macro index S "<shell-escape>${pkgs.isync}/bin/mbsync -a && ${pkgs.notmuch}/bin/notmuch new<Enter>" "sync mail"
              macro index \\ "<vfolder-from-query>" "search mail with notmuch"

              bind index,pager \Ck sidebar-prev
              bind index,pager \Cj sidebar-next
              bind index,pager \Co sidebar-open
              bind index,pager B sidebar-toggle-visible
            '';
          };
        }
      )
    ];
  };
}
