#!/usr/bin/env bash
# Exercise the CLI without connecting to a target or invoking a real install.
set -euo pipefail
cd "$(dirname "$0")/.."
bin=$(mktemp -d)
trap 'rm -rf "$bin"' EXIT
export PATH="$bin:$PATH"
cat >"$bin/nix" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
case "$*" in
  'eval --json .#targets') echo '{"netbook":"netbook","netbook-encrypted":"netbook-encrypted","bogo":"bogo"}' ;;
  'eval --json .#nixosConfigurations.netbook-encrypted.config --apply '*)
    echo '{"disks":{"disk":"/dev/test"},"encrypted":true}' ;;
  'eval --json .#nixosConfigurations.bogo.config --apply '*)
    echo '{"disks":{"disk":"/dev/test"},"encrypted":false}' ;;
  'run .#nixos-anywhere -- '*)
    [[ $8 == --extra-files ]]
    hash=$9/etc/nixos/initial-password-hash
    [[ $(<"$hash") == '$y$'* && $(stat -c %a "$hash") == 600 ]]
    if [[ $5 == .#netbook-encrypted ]]; then
      [[ ${10} == --disk-encryption-keys && ${11} == /tmp/disk-password ]]
      [[ $(<"${12}") == 'test-key' && $(stat -c %a "${12}") == 600 ]]
    else
      [[ $# == 9 ]]
    fi
    dirname "$9" >"$test_dir/temp"
    echo "$*"
    exit "${installer_exit:-0}" ;;
  'flake update'*) echo "$*" ;;
  'eval --no-update-lock-file --json .#nixosConfigurations --apply builtins.attrNames') echo '["basic","netbook"]' ;;
  'eval --no-update-lock-file --json .#checks.x86_64-linux --apply builtins.attrNames') echo '["switch","nix"]' ;;
  'eval --no-update-lock-file --raw .#nixosConfigurations.'*'.config.system.build.toplevel.drvPath') echo "$4" >> "$test_dir/checked" ;;
  'build --no-update-lock-file --no-link .#checks.x86_64-linux.switch .#checks.x86_64-linux.nix') echo "$*" ;;
  'build .#nixosConfigurations.netbook.config.system.build.toplevel --out-link '*) touch "$4" ;;
  'run .#nvd -- diff /run/current-system '*) test -e "$6"; echo "$*" ;;
  *) exit 1 ;;
esac
STUB
cat >"$bin/nixos-rebuild" <<'STUB'
#!/bin/sh
echo "$*"
STUB
cat >"$bin/ssh" <<'STUB'
#!/bin/sh
echo "${remote_target:-}"
STUB
export test_dir="$bin"
sed -i "1c#!$(command -v bash)" "$bin/nix"
chmod +x "$bin"/*
check() { [[ $1 == *"$2"* ]] || { echo "Expected '$2' in '$1'" >&2; exit 1; }; }
reject() { if ./switch "$@" </dev/null; then exit 1; fi; }

listing=$(./switch list)
check "$listing" 'netbook'
[[ $listing != *-encrypted* ]]
check "$(./switch netbook build)" 'build --flake .#netbook'
check "$(./switch -C work bogo --remote root@pc test)" 'test --target-host root@pc --flake .#bogo'
check "$(./switch --remote pc netbook boot --ask-elevate-password)" \
  'boot --target-host niels@pc --elevate sudo --flake .#netbook --ask-elevate-password'
check "$(printf 'netbook\n' | script -qec './switch --remote pc' /dev/null)" \
  'switch --target-host niels@pc --elevate sudo --flake .#netbook'
check "$(./switch --update)" 'flake update'
check "$(./switch --update nixpkgs home-manager)" 'flake update nixpkgs home-manager'
check "$(./switch --check)" 'build --no-update-lock-file --no-link'
[[ $(wc -l < "$bin/checked") == 2 ]]
check "$(./switch --diff netbook)" 'run .#nvd -- diff /run/current-system'
check "$(remote_target=netbook-encrypted ./switch --remote pc netbook)" '--flake .#netbook-encrypted'
output=$(printf 'netbook\nerase root@pc\nlogin\nlogin\ntest-key\ntest-key\n' |
  script -qec './switch --install pc' /dev/null)
check "$output" '/dev/test'
check "$output" 'run .#nixos-anywhere -- --flake .#netbook-encrypted --target-host root@pc'
test ! -e "$(<"$bin/temp")"
if printf 'erase root@pc\nlogin\nlogin\n' | script -qec 'installer_exit=3 ./switch bogo --install pc' /dev/null; then exit 1; fi
test ! -e "$(<"$bin/temp")"
if printf 'erase root@pc\nlogin\nlogin\ntest-key\nwrong\n' | script -qec './switch netbook --install pc' /dev/null; then exit 1; fi
remote_target=bogo reject --remote pc netbook
reject --update --install pc
reject --diff netbook test
reject --check netbook
if printf 'no\n' | script -qec './switch netbook --install pc' /dev/null; then exit 1; fi
reject --remote
reject --remote pc
reject --remote pc unknown
reject --install pc netbook
reject --install pc netbook test
reject --install pc --remote pc netbook
reject --remote pc netbook --target-host other
echo "Switch tests passed"
