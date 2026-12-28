{
  writeShellApplication,
  jq,
  mkpasswd,
}:
writeShellApplication {
  name = "switch";
  runtimeInputs = [
    jq
    mkpasswd
  ];
  text = builtins.readFile ./switch.sh;
}
