{ ... }: {
  flake.modules.homeManager.bash =
    { pkgs, ... }:
    {
      programs.bash = {
        enable = true;
        enableCompletion = true;
        bashrcExtra = ''
          TERM="xterm-256color"
          PS1="\[\e[1;32m\]\u\[\e[0m\]@\[\e[1;31m\]$HOSTNAME\[\e[0m\]:\[\e[1;34m\]\w\[\e[0m\]\$ "
        '';
      };
    };
}
