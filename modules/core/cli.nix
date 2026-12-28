{ ... }: {
  flake.modules.homeManager.cli = { pkgs, ... }: {
    home.packages = [
      # helpers
      pkgs.nvimpager
      pkgs.htop
      pkgs.rsync
      pkgs.jq
      pkgs.ripgrep
      pkgs.tree
      pkgs.unzip
      pkgs.zip
      pkgs.bat
    ];
    home.sessionVariables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
      PAGER = "nvimpager";
      MANPAGER = "nvimpager -c 'set ft=man'";
    };

    programs.lazygit = {
      enable = true;
      settings = {
        gui = {
          nerdFontsVersion = "3";
          showDivergenceFromBaseBranch = "arrowAndNumber";
          # aurora-ish theme
          theme = {
            activeBorderColor = [
              "#be9af7"
              "bold"
            ]; # purple
            inactiveBorderColor = [ "#645775" ];
            selectedLineBgColor = [ "#3f4060" ];
            optionsTextColor = [ "#6690c4" ];
            cherryPickedCommitBgColor = [ "#3f4060" ];
            cherryPickedCommitFgColor = [ "#be9af7" ];
            unstagedChangesColor = [ "#ff5874" ];
            defaultFgColor = [ "#e7d3fb" ];
          };
          authorColors = {
            "*" = "#be9af7";
          };
        };

        git = {
          parseEmoji = true;
        };

        os = {
          # open files back in the SAME nvim when launched from inside it
          editPreset = "nvim";
        };
        disableStartupPopups = true;
        promptToReturnFromSubprocess = false;
      };
    };
  };
}
