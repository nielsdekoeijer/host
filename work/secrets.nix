let
  niels = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGCOaFvac4Ra2ZW3pKwV04NDgtio/y8sVDxTVAkWnnDD niels@bogo";
in
{
  "modules/networking/wg0.age".publicKeys = [ niels ];
}
