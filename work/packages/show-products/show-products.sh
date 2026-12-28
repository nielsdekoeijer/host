# The picker needs IPv4 for its SSH tunnel. The CLI lists both families.
avahi-browse -rtp _bangolufsen._tcp |
  awk -F';' -v mode="${1:-}" '
    !/^=/ || (mode == "--picker" && $3 != "IPv4") { next }
    !seen[$4,$8]++ { print $4 (mode == "--picker" ? " | " : " ") $8 }
  '
