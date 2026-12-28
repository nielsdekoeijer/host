{
  writeShellApplication,
  coreutils,
  grim,
  slurp,
  systemd,
  wl-clipboard,
  wl-screenrec,
}:
writeShellApplication {
  name = "grab";
  runtimeInputs = [
    coreutils
    grim
    slurp
    systemd
    wl-clipboard
    wl-screenrec
  ];
  text = builtins.readFile ./grab.sh;
}
