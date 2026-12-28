#!/usr/bin/env bash
set -euo pipefail

mode=${1:-shot}
unit=grab-record.service
case "$mode" in
  shot) dir="${XDG_PICTURES_DIR:-$HOME/Pictures}/Screenshots" ;;
  record)
    if systemctl --user is-active --quiet "$unit"; then
      exec systemctl --user stop "$unit"
    fi
    dir="${XDG_VIDEOS_DIR:-$HOME/Videos}/Recordings" ;;
  *) echo "Usage: grab [shot|record]" >&2; exit 2 ;;
esac

# Escape cancels the selection before we create anything.
region=$(slurp) || exit 0
umask 077
mkdir -p "$dir"
file="$dir/$(date +%F_%H-%M-%S-%N)"
if [[ $mode == shot ]]; then
  grim -g "$region" "$file.png"
  echo "$file.png"
  wl-copy --type image/png < "$file.png"
else
  # SIGINT finalizes the MP4. A dedicated unit leaves other recorders alone.
  systemd-run --user --collect --unit="$unit" --property=KillSignal=SIGINT \
    --property=PartOf=graphical-session.target --property=UMask=0077 \
    --setenv=WAYLAND_DISPLAY "$(command -v wl-screenrec)" --no-hw -g "$region" -f "$file.mp4"
  echo "$file.mp4"
fi
