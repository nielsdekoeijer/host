#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'HELP'
switch [-C directory] list
switch [-C directory] --fmt                 Format Nix files in this flake
switch [-C directory] --update [input ...]  Update only the selected flake lock
switch [-C directory] --check               Evaluate systems and run flake checks
switch [-C directory] --diff [target]       Compare a build to this running system
switch [-C directory] [target] [action] [rebuild flags...]
switch [-C directory] --remote [user@]host [target] [action] [rebuild flags...]
switch [-C directory] --install [user@]host [target]

Actions: switch (default), test, boot, build, dry-build
Local rebuilds reuse /etc/nixos-target. Remote runs prompt for a missing target.
Remote rebuilds use niels by default. Installation uses root, selects the
encrypted variant when available, and erases the configured disks.
HELP
}
fail() { echo "$*" >&2; exit 2; }

check_flake() {
  # A single flake check retains every evaluated system until the end.
  # Use a fresh evaluator per output to fit on the netbook without swap.
  local systems checks system check
  local -a builds=()
  systems=$(nix eval --no-update-lock-file --json .#nixosConfigurations --apply builtins.attrNames)
  checks=$(nix eval --no-update-lock-file --json .#checks.x86_64-linux --apply builtins.attrNames)
  while IFS= read -r system; do
    echo "Checking $system" >&2
    nix eval --no-update-lock-file --raw ".#nixosConfigurations.$system.config.system.build.toplevel.drvPath" >/dev/null
  done < <(jq -r '.[]' <<<"$systems")
  while IFS= read -r check; do
    builds+=(".#checks.x86_64-linux.$check")
  done < <(jq -r '.[]' <<<"$checks")
  (( ${#builds[@]} )) || fail "No flake checks found."
  nix build --no-update-lock-file --no-link "${builds[@]}"
  echo "All checks passed."
}

mode=local
destination=
target=
action=
while (( $# )); do
  case $1 in
    -h|--help) usage; exit ;;
    -C) cd "${2:?Missing flake directory}"; shift 2 ;;
    --fmt)
      [[ $mode == local && -z $action && -z $target && $# == 1 ]] || fail "Run --fmt on its own."
      git ls-files --cached --others --exclude-standard -z -- '*.nix' ':!work/**' |
        while IFS= read -r -d '' file; do
          if [[ -f $file && ! -L $file ]]; then printf './%s\0' "$file"; fi
        done | xargs -0 -r nix fmt --
      exit ;;
    --update|--check)
      [[ $mode == local && -z $action && -z $target ]] || fail "Run $1 on its own."
      command=$1
      shift
      if [[ $command == --check ]]; then
        (( $# == 0 )) || fail "Check takes no arguments."
        check_flake
        exit
      fi
      for input in "$@"; do
        [[ $input != -* ]] || fail "Expected an input name after --update."
      done
      exec nix flake update "$@" ;;
    --diff)
      [[ $mode == local ]] || fail "Diff compares against the local system."
      mode="diff"; shift ;;
    --install|--remote)
      [[ $mode == local ]] || fail "Choose only one deployment mode."
      mode=${1#--}
      destination=${2:-}
      [[ $destination =~ ^([a-zA-Z0-9_][a-zA-Z0-9_.-]*@)?[a-zA-Z0-9:][a-zA-Z0-9_.:-]*$ ]] ||
        fail "Expected an IP or [user@]host after $1."
      shift 2 ;;
    switch|test|boot|build|dry-build|list)
      [[ -z $action ]] || fail "Choose only one action."
      action=$1; shift ;;
    -*) break ;;
    *)
      [[ -z $target ]] || fail "Unexpected argument: $1"
      target=$1; shift ;;
  esac
done
for arg in "$@"; do
  case $arg in
    --remote|--install|--diff|--update|--check|--fmt) fail "Put switch options before rebuild flags." ;;
    --target-host|--target-host=*|--flake|--flake=*)
      [[ $mode == local ]] || fail "Cannot override the deployment destination or flake." ;;
  esac
done

targets=$(nix eval --json .#targets)
list_targets() {
  jq -r '. as $all | to_entries[]
    | select((.key | endswith("-encrypted")) and ($all[.key | rtrimstr("-encrypted")] != null) | not)
    | [.key, .value] | @tsv' <<<"$targets"
}
if [[ $action == list ]]; then
  [[ $mode == local && -z $target && $# == 0 ]] || fail "Use list on its own."
  list_targets
  exit
fi
if [[ $mode == diff || $mode == install ]]; then
  [[ -z $action && $# == 0 ]] || fail "The $mode command does not accept a rebuild action or flags."
fi

current=
if [[ $mode == local || $mode == diff ]]; then
  if [[ -r /etc/nixos-target ]]; then current=$(</etc/nixos-target); fi
  target=${target:-$current}
fi
if [[ -z $target ]]; then
  list_targets >&2
  [[ -n $destination && -t 0 ]] || fail "Specify a target from the list."
  read -rp "Target for $destination: " target
fi
jq -e --arg key "$target" 'has($key)' <<<"$targets" >/dev/null ||
  fail "Unknown target '$target' in $PWD. Run switch list in this directory."

if [[ $mode == remote ]]; then
  [[ $destination == *@* ]] || destination="niels@$destination"
  current=$(ssh "$destination" 'if test -e /etc/nixos-target; then cat /etc/nixos-target; fi')
fi
# A short name must keep the active disk layout on subsequent rebuilds.
if [[ $current == "$target-encrypted" ]] ||
   { [[ $mode == install ]] && jq -e --arg key "$target-encrypted" 'has($key)' <<<"$targets" >/dev/null; }; then
  target+=-encrypted
fi
if [[ $mode == remote && -n $current && $current != "$target" ]]; then
  fail "Remote system reports '$current', refusing to deploy '$target'."
fi
host=$(jq -er --arg key "$target" '.[$key] // empty' <<<"$targets") ||
  fail "No configuration for '$target'."

if [[ $mode == diff ]]; then
  temp=$(mktemp -d)
  trap 'rm -rf -- "$temp"' EXIT
  nix build ".#nixosConfigurations.$host.config.system.build.toplevel" --out-link "$temp/system"
  nix run .#nvd -- diff /run/current-system "$temp/system"
  exit
fi

read_secret() {
  local first second
  IFS= read -rsp "$1: " first
  echo >&2
  [[ -n $first ]] || fail "Empty password."
  IFS= read -rsp "Confirm $1: " second
  echo >&2
  [[ $first == "$second" ]] || fail "Passwords did not match."
  printf '%s' "$first"
}

if [[ $mode == install ]]; then
  [[ $destination == *@* ]] || destination="root@$destination"
  layout=$(nix eval --json ".#nixosConfigurations.$host.config" --apply 'c: {
    disks = builtins.mapAttrs (_: disk: disk.device) c.disko.devices.disk;
    encrypted = c.boot.initrd.luks.devices ? cryptroot;
  }')
  jq -e '.disks | length > 0 and all(.[]; type == "string" and length > 0)' <<<"$layout" >/dev/null ||
    fail "Installation requires a Disko configuration with explicit devices."
  encrypted=$(jq -r '.encrypted' <<<"$layout")
  if [[ $target == *-encrypted && $encrypted != true ]]; then
    fail "The encrypted target has no cryptroot volume."
  fi
  echo "Installing $PWD#$host on $destination will ERASE these configured disks:" >&2
  jq -r '.disks[]' <<<"$layout" >&2
  echo "LUKS root encryption: $encrypted" >&2
  [[ -t 0 ]] || fail "Installation requires interactive confirmation."
  read -rp "Type 'erase $destination' to continue: " confirmation
  [[ $confirmation == "erase $destination" ]] || fail "Installation cancelled."

  set +x
  umask 077
  temp=$(mktemp -d /dev/shm/switch.XXXXXXXXXX)
  trap 'rm -rf -- "$temp"' EXIT
  trap 'exit 1' HUP INT TERM
  mkdir -m 755 "$temp/files" "$temp/files/etc" "$temp/files/etc/nixos"
  read_secret "Initial login password" | mkpasswd -m yescrypt --stdin >"$temp/files/etc/nixos/initial-password-hash"
  install_args=(--extra-files "$temp/files")
  if [[ $encrypted == true ]]; then
    read_secret "LUKS passphrase" >"$temp/disk-password"
    install_args+=(--disk-encryption-keys /tmp/disk-password "$temp/disk-password")
  fi
  nix run .#nixos-anywhere -- --flake ".#$host" --target-host "$destination" "${install_args[@]}"
  exit
fi

action=${action:-switch}
opts=()
if [[ $mode == remote ]]; then
  opts+=(--target-host "$destination")
  echo "Remote destination: $destination" >&2
fi
case $action in
  switch|test|boot)
    if [[ $destination != root@* ]]; then
      opts+=(--elevate sudo)
    fi ;;
esac
echo "$action $target ($host) from $PWD" >&2
exec nixos-rebuild "$action" "${opts[@]}" --flake ".#$host" "$@"
