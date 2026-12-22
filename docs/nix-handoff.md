# Ubuntu Nix pilot handoff

Checkpoint on 2026-12-22 for `aucker@amadeus`. Resume at
[NIX-04 in the roadmap](../ARCHITECTURE_ROADMAP.md#nix-pilot-on-ubuntu).
The migration is complete. Skip the old bootstrap and migration scripts.

## Working baseline

- The repository build matched active Home Manager generation 2. Generation 1
  only tested Hello. All 14 tools are managed through `home-manager-path`.
- Edit `nix/packages.nix` for tools and `nix/hosts/amadeus.nix` for host settings.
  Use the explicit repository flake below. The original configuration in
  `~/.config/home-manager` is a fallback and can diverge.
- Ubuntu supplies Stow. All eight Fish links passed inspection. The private
  proxy functions live in `~/.config/fish/local.fish`. The original Fish file
  is backed up in `~/.local/state/fish-before-stow.RI7DRP/` on this host.
- Git baseline: `cbe02a0` contains the Nix configuration and `bb2f27c`
  contains the [Ubuntu bootstrap guide](ubuntu-server-bootstrap.md).
  Keep the generated `result` symlink out of commits.
- On 2026-12-22, all 14 executable paths matched generation 2. Its Nix
  closure was 1.1 GiB, including shared dependencies. The filesystem
  containing the store had 428 GiB available. Stow verified all eight
  Fish links and five Git links.
- A fresh local Fish login in a pseudo-terminal selected and executed a
  test command through Ctrl-R and fzf with isolated history. All 13 portability
  tests passed on the host in 0.607 seconds, including the tmux test.

## Next session

1. Confirm the same history search over a new SSH connection while the
   current session remains open. This also checks Bash handing off to Fish.
2. After committing the source migration, run
   `bash scripts/linux/preview-nix-update.sh` from the repository root.
   Review the lock diff and closure comparison before applying an update.
3. Continue NIX-04 through 2027-01-19 or later. Test two updates
   and a fresh fetch of locked inputs.
   Keep macOS on Homebrew during the trial. Revisit CLI migration and keeping
   Homebrew for casks only after evaluating the results.

```sh
cd ~/config
git status --short
home-manager generations
nix profile list
./bin/dotfiles status fish git
nix path-info -Sh "$(readlink -f ~/.local/state/nix/profiles/home-manager)"
df -h /nix/store
python3 -B tests/test_runtime_portability.py
```

## Rollback rehearsal

Run on amadeus while no other profile changes are in progress.

```bash
cd ~/config
bash scripts/linux/check-home-rollback.sh
```

The script first checks that the locked build matches the active generation.
It adds Hello in a temporary copy, activates it, runs Hello, and restores the
original store path on exit. It checks the 14 executable paths before, during
and after the test. The checkout and lock file stay unchanged. A new generation
number can point to the same restored store path.

Record success only after seeing `Rollback verified. All 14 tools restored.`
If interrupted before restoration, run the printed recovery command and
check `home-manager generations`. The original generation contains all 14
tools. Avoid selecting the old Hello-only bootstrap generation by number.

## Trial log

Use the same closure and filesystem measurements after each update. Record
the Git revision and generation before attempting rollback.

| Checkpoint | Date | Generation | Closure | Free space | Duration and issues |
| --- | --- | --- | --- | --- | --- |
| Baseline | 2026-12-22 | 2 | 1.1 GiB | 428 GiB | Initial channel download stalled. USTC worked. |
| Source migration | 2026-12-22 | 4 | 1.1 GiB | — | GitHub revision `1e69be93f906` matched the active generation. No packages upgraded. |
| Update 1 | Pending | | | | |
| Update 2 | Pending | | | | |
| Rollback and restore | 2026-12-22 | 2 → 3 → 4 | 1.1 GiB | 428 GiB | At `bb2f27c`, generation 3 ran Hello. Generation 4 matched generation 2 exactly. All 14 tools restored. |

## Applying future package changes

Stage new Nix files so the Git-backed flake can see them. Run from `~/config`
in a shell with Nix daemon access. Inspect the build before switching.

```sh
home-manager build --flake ./nix#aucker@amadeus
home-manager switch --flake ./nix#aucker@amadeus
```
