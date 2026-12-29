# Niels’ NixOS systems

The root flake exports a shared NixOS base and builds the personal systems.
The separate [work flake](work/README.md) consumes the same base. Work inputs
are excluded from personal evaluation. While nested, tracked work files still
enter Git history and the source snapshot.

## Daily use

Run from the checkout. The first activation installs `switch` system-wide
and records the selected configuration in `/etc/nixos-target`. Use `./switch`
for changes to the CLI that have yet to be activated.

```bash
./switch list
./switch --fmt                   # format personal Nix files
./switch --check
./switch --diff netbook          # build and compare, no activation
./switch netbook test            # temporary activation
./switch netbook                 # activate and set boot default
switch                           # reuse the active target
switch --update                  # refresh the lock, review before switching
switch -C work --diff bogo
```

See [the switch guide](docs/switch.md) for individual input updates, remote
deployment, encrypted installation and CI. The root lock and work lock are
independent. After updating the base, use `./switch -C work --update base`
to advance its dependencies in the work lock.

## Software selection

Every target includes Bash, Git, LazyGit, Neovim with Nix tooling, direnv,
NetworkManager, the latest locked Linux kernel, weekly garbage collection
of generations older than 30 days and store optimisation.

| Target | Desktop and hardware | Applications and development |
| --- | --- | --- |
| [basic](modules/machines/basic.nix) | Console | Shared tools only |
| [netbook](modules/machines/netbook.nix) | Intel, 24 GiB swap | Firefox, Codex, Antigravity CLI, Typst |
| [laptop](modules/machines/laptop.nix) | NVIDIA PRIME, 16 GiB swap | Firefox, Codex, Antigravity CLI, Typst, C/C++, Python, Steam, Discord |
| [bogo](work/modules/machines/bogo.nix) | NVIDIA, 32 GiB swap | Firefox, Claude Code, Antigravity CLI, C/C++, Python, rootless Docker, work tools |

### Laptop controls

All laptops share Hyprland, GDM, Waybar, Wofi, Ghostty, PipeWire, Hypridle
and Hyprlock. Each machine selects its own displays. XWayland runs legacy X11
applications. The NVIDIA module selects the driver without enabling Xorg.

| Action | Binding |
| --- | --- |
| Select region, save PNG and copy image | Print or Super+Shift+S |
| Select region and record silent MP4, press again to stop | Shift+Print or Super+Shift+R |
| Lock the session | Super+Ctrl+L |
| Adjust brightness by 5% | Hardware brightness keys |

`grab shot` and `grab record` use the same region selector. See
[grab.sh](packages/grab/grab.sh). Files go under `Pictures/Screenshots`
and `Videos/Recordings`. The session locks after five idle minutes and
before sleep. Displays turn off after ten idle minutes.

The [laptop module](modules/hardware/laptop.nix) imports generic laptop and
SSD profiles from nixos-hardware. Use `powerprofilesctl`, `upower` and
`fwupdmgr` for power and firmware management. A udev rule requests an 80%
charge ceiling on batteries exposing `charge_control_end_threshold`. Override
`laptop.chargeLimit` per machine or set it to `null` to skip the rule.
The HP netbook currently exposes no such attribute.

Each laptop selects `laptop.swapGiB` for a disk-backed `/var/lib/swapfile`.
The netbook uses 24 GiB with no ZRAM. Activation allocates disk space.
Use `swapon --show` to check the active swap after switching.

### Coding assistants

[The assistant helper](lib/assistant.nix) configures Home Manager launchers for
[Antigravity](modules/applications/antigravity.nix),
[Codex](modules/applications/codex.nix) and
[Claude Code](modules/applications/claude.nix) with a
locked Nixpkgs fallback. Antigravity also installs Chromium and Node.js (`npx`)
for its `/browser` Chrome DevTools MCP integration. A systemd user timer builds
the matching CLI from
the moving nixos-unstable branch daily and after login. This is intentionally
independent of the system lock. The launcher prefers the last successful
update under `$XDG_STATE_HOME/nix-assistants` (default `~/.local/state/nix-assistants`).
Updates require network access. No credentials are managed here.

```bash
systemctl --user status refresh-codex.timer
systemctl --user start refresh-codex.service
journalctl --user -u refresh-codex.service
```

Use `refresh-agy` for Antigravity CLI (`agy`) on all three laptops and
`refresh-claude` for Claude Code on Bogo. Check `type -a codex` after activating on
the netbook. An older imperative `codex-cli-nix` profile entry may take
precedence. Verify the managed executable at `/etc/profiles/per-user/niels/bin/codex`
before retiring that entry with `nix profile remove codex-cli-nix`.

## Storage and installation

**An ordinary rebuild does not encrypt an existing filesystem.** Standard
machines have two generated configurations. The short output preserves the
existing plain ext4 layout. The `-encrypted` output uses a 1 GiB unencrypted
EFI system partition and a LUKS2 container with ext4 for root, home and any
swap file. They share the same hostname. Using the wrong output for the
installed disk may leave the machine unbootable. Use `switch` to preserve the
recorded layout and avoid calling nixos-rebuild with the short output on an
encrypted install.

**Fresh installation erases the configured disk.** The controller selects the
encrypted variant automatically. Verify the device ID and SSH fingerprint
against the live console first. Read [the installation guide](docs/switch.md#fresh-installation).
Boot the target from an official NixOS installation ISO and run
`./switch --install IP TARGET` from the controller.

Existing mutable user passwords survive upgrades. Change any old temporary
password with `passwd` before relying on screen locking. The fresh installer
provisions a password hash for the first account creation. The installed base
doesn't enable SSH. Configure access explicitly for machines you manage remotely.

## Adding a machine

All Nix files in `modules/` are discovered as flake-parts modules.
[The machine helper](lib/machines.nix) adds the base automatically. For example,
create `modules/machines/travel.nix` and add it to Git.

```nix
{ config, ... }: {
  machines.travel = {
    device = "/dev/disk/by-id/REPLACE-WITH-THE-ACTUAL-DISK";
    modules = with config.flake.modules.nixos; [
      personal
      devPython
      { laptop.chargeLimit = 85; }
    ];
  };
}
```

Add hardware settings from `nixos-generate-config --show-hardware-config
--no-filesystems` outside the discovery tree and import them in the machine
module list. Check the bootloader, account and state version before deployment.
Set `machines.travel.disk` to a custom NixOS storage module to replace both
standard layouts. Custom layouts must supply their own encryption settings.

[Development modules](modules/development) combine each toolchain with its
editor settings. [Desktop](modules/desktop),
[hardware](modules/hardware) and [application](modules/applications) features
are selected through `flake.modules.nixos`. The work flake imports the
exported `flakeModules.default` machine helper.

The design follows the [dendritic pattern](https://github.com/mightyiam/dendritic)
and [flake-parts modules](https://flake.parts/options/flake-parts-modules.html).
