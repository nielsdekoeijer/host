# The existing hosts have plain ext4. New installations put the same
# filesystem inside LUKS2, keeping only the UEFI partition unencrypted.
{
  device,
  encrypted,
  legacyEspSize,
}:
let
  root = {
    type = "filesystem";
    format = "ext4";
    mountpoint = "/";
  };
in
{
  disko.devices.disk.vdb = {
    inherit device;
    type = "disk";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          type = "EF00";
          size = if encrypted then "1G" else legacyEspSize;
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
          };
        };
        root = {
          size = "100%";
          content =
            if encrypted then
              {
                type = "luks";
                name = "cryptroot";
                extraFormatArgs = [
                  "--type"
                  "luks2"
                ];
                passwordFile = "/tmp/disk-password";
                content = root;
              }
            else
              root;
        };
      };
    };
  };
}
