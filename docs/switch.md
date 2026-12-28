# Maintaining and deploying a system

Use `./switch` from the root checkout for the newest CLI. The installed
`switch` command reflects the version in the active generation. Both commands
use the current flake directory by default. Put `-C work` first to select
the work flake. A standalone work checkout can bootstrap the command with
`nix run .#switch -- list`.

## Review a dependency update

```bash
./switch --update nixpkgs home-manager
git diff -- flake.lock
./switch --check
./switch --diff netbook
./switch netbook test
./switch netbook
```

- `./switch --fmt` formats tracked and non-ignored new Nix files with the
  flake's formatter. Use `./switch -C work --fmt` for the separate work tree.
- `--update` runs `nix flake update`. Omit the input names to update all inputs
  in this flake. The command leaves the new lockfile in your checkout for review.
- `--check` evaluates each machine separately to limit memory use and builds
  every flake check without changing the lock. These include formatting, Statix, Deadnix, ShellCheck and
  stubbed CLI tests. To build the complete system, use `./switch netbook build`.
- `--diff` builds the selected target and compares its closure with the active
  local system using nvd. It uses a temporary output link and does not activate.
- `test` activates temporarily. The last command changes the boot default.
  Omit the target on subsequent local rebuilds to reuse `/etc/nixos-target`.

Run `./switch -C work --update base` to refresh the base in the work lock
after changing shared inputs. Run `./switch -C work --check` with access to
the private repositories. The personal checks exclude the nested work tree.

GitHub Actions checks root changes and prepares a weekly pull request for
the personal lockfile after checks pass. This requires permission for Actions
to create pull requests in the repository settings. The workflow never
activates a configuration. The work flake stays outside the personal job.
After splitting it out, use `nix flake check --no-update-lock-file` in a
private runner with read access to the private inputs.

## Existing remote system

```bash
./switch --remote niels@pc netbook test --ask-elevate-password
./switch --remote niels@pc netbook switch --ask-elevate-password
```

Ensure the new configuration preserves SSH access and the target's disk
layout. Verify SSH in another session between these commands. The CLI
checks the target's `/etc/nixos-target` over SSH and refuses a different
recorded target. Both local and remote rebuilds reuse the installed
encrypted variant when you type its short name. For a machine without
this marker, verify its storage configuration before adopting it.

## Fresh installation

**Installation destroys data on the selected disks.** Start a NixOS live
installer, configure temporary SSH access and verify the host fingerprint
against its console before saving the host key on the controller. Check
the target's disk by model, serial and path. The installer enforces
[SSH host key checking](https://man.openbsd.org/ssh_config#StrictHostKeyChecking).
The installed OS can generate a different host key on first boot.

```bash
./switch --install root@pc netbook
```

Omit the target to select one interactively. Standard targets automatically
use their `-encrypted` variant for fresh installs. Custom disk modules must
supply their own layout. The CLI displays whether it detects a LUKS
`cryptroot` and lists the configured device paths. It does not probe the
remote hardware. Confirm the destination, then type the initial login
password twice and a separate LUKS passphrase twice. Keep the passphrase
available at the machine for boot.

The controller creates a private directory on `/dev/shm` and removes it
when the installer exits. [nixos-anywhere](https://github.com/nix-community/nixos-anywhere/blob/main/docs/howtos/secrets.md)
sends the LUKS passphrase to the live installer as `/tmp/disk-password`
and a yescrypt hash to `/etc/nixos/initial-password-hash` on the installed
system. If installation fails after upload, reboot the live installer or
remove the temporary passphrase file there before leaving the machine.
