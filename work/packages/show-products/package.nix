{
  writeShellApplication,
  avahi,
  gawk,
}:
writeShellApplication {
  name = "show-products";
  runtimeInputs = [
    avahi
    gawk
  ];
  text = builtins.readFile ./show-products.sh;
}
