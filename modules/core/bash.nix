{ ... }: {
  flake.modules.homeManager.bash = {
    programs.bash = {
      enable = true;
      enableCompletion = true;
      bashrcExtra = ''
        TERM="xterm-256color"
        PS1="\''${NIX_DEVSHELL:+(shell:\$NIX_DEVSHELL) }\[\e[1;32m\]\u\[\e[0m\]@\[\e[1;31m\]$HOSTNAME\[\e[0m\]:\[\e[1;34m\]\w\[\e[0m\]\$ "
      '';
    };
  };
}
