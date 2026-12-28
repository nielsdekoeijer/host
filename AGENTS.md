# Working on this NixOS configuration

## Where changes belong

- The root flake owns shared features and personal machines. `work/` is a
  separate flake with its own lock. Keep corporate settings, private inputs
  and secrets there. Consume the base through `inputs.base` so work can move
  to its own repository without rewriting imports.
- Both flakes discover every `.nix` file under their respective `modules/`.
  Define features with `flake.modules.nixos` or `flake.modules.homeManager`.
  Keep plain helpers outside those trees. Select features in the relevant
  `modules/machines/` file. Keep `basic` usable without a desktop.
- Pair language tools and Neovim settings in `modules/development/`. Check
  whether an enabled program already installs its package before adding it.
- Run `git status --short` before editing. Preserve existing staged changes.
  Use `git add -N -- <new-files>` so Git flakes can see new modules and assets.

## Checking changes

- Use the checkout's `./switch`. The installed command reflects the active
  generation. `./switch --check` evaluates systems one at a time to fit the
  netbook's memory and runs the root checks. `./switch netbook build` builds
  that system without activating it.
- For shared or work changes, also use `./switch -C work --check`. Bogo needs
  private Cimple access. Report any verification gap and keep Cimple enabled.
- After changing shared inputs, refresh the downstream pin with
  `./switch -C work --update base`. Review both lockfile diffs.

## Deployment

Bare `./switch` activates a system. `test` also changes the running machine.
Only deploy when requested. `--install` erases disks. Preserve the existing
and encrypted layouts in `lib/machines.nix` and the target selection in
`switch`. See [the deployment guide](docs/switch.md) before changing either.
