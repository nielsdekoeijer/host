#!/usr/bin/env bash
# The controller owns the only disk selection, confirmation and installation path.
set -euo pipefail

ip -brief address
lsblk -o NAME,SIZE,MODEL,SERIAL,MOUNTPOINTS
for key in /etc/ssh/ssh_host_*_key.pub; do
  if [[ -f $key ]]; then ssh-keygen -lf "$key"; fi
done
cat <<'HELP'

Connect to the network and add the controller's SSH public key to
/root/.ssh/authorized_keys on this live system. From the controller:
  ssh root@IP
Check the displayed host fingerprint against this console and verify the
target disk. Exit SSH, then run in the correct configuration checkout:
  ./switch --install IP TARGET

The installation erases the selected disk. Keep this console available to
unlock the encrypted root filesystem after reboot.
HELP
