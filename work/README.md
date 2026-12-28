# Work systems

Run commands from this directory. The first run can use the base's packaged
switch command without a local copy of the script.

```bash
nix run .#switch -- list
nix run .#switch -- bogo build
nix run .#switch -- bogo
switch                       # reuse the active target
nix flake check --no-build
```

From the parent checkout, `./switch -C work bogo build` also works.
For remote activation, use `switch -C work --remote IP bogo` after configuring SSH access.
For a fresh install, `switch -C work --install IP bogo` requires interactive disk erasure confirmation.

[Bogo](modules/machines/bogo.nix) imports the base flake's machine helper.
`bogo` uses the shared desktop, NVIDIA and [work defaults](modules/work.nix),
including Claude Code, Antigravity CLI, rootless Docker, the work Git identity, clangd wrapper and device discovery.
The user service sets DOCKER_HOST to the rootless socket. Existing rootful
images and volumes stay separate. The CLI updaters are `refresh-claude.timer` and `refresh-agy.timer`.

It also includes Intune, Mozart netboot, Beoguard,
OpenConnect, Cimple and [Pijpkijk](modules/audio/pijpkijk.nix). The Pijpkijk
module provides the binary, mDNS picker, SSH tunnel and desktop entry
together. Add it independently to another machine's module list.

`bogo` needs SSH access to the private cimple and cimple-fill inputs. Beoguard
uses the encrypted file in modules/networking and the existing agenix identity at
`/home/niels/.ssh/agenix`. Keep that private key outside Git.

## Moving to a separate repository

1. Publish the base revision with the module exports. Copy this directory,
   including its lockfile and encrypted file, into a private repository.
2. Change `base.url` in flake.nix from `path:..` to
   `github:nielsdekoeijer/host` once the revision is on the default branch.
   Use a branch or commit suffix if needed.
3. Run `nix flake update base`, then `nix flake check --no-build` and commit
   the new lock. Nixpkgs and flake-parts follow the base.
4. Remove the nested copy after verifying the separate checkout. Previously
   committed material remains in the original repository's history.

For local development after the split, try
`nix flake check --no-build --override-input base path:/absolute/path/to/host`.

## Private checks

After splitting, the [work workflow](.github/workflows/check.yml) runs only
in a private repository on pushes to main or manual dispatch. Use a trusted
Linux x86_64 runner labelled `nix-work` with Nix and read access to the
private inputs. Keep its credentials off untrusted pull request runners.
