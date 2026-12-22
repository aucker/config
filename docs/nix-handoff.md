# Ubuntu Nix pilot handoff

Checkpoint on 2026-12-22 for `aucker@amadeus`. Resume at
[NIX-03 in the roadmap](../ARCHITECTURE_ROADMAP.md#nix-pilot-on-ubuntu).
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
- At handoff, five Nix files were staged. The roadmap and Fish edits were
  unstaged and this note was new. Nothing was committed or pushed. Review
  both diffs before saving a baseline. Exclude the generated `result` symlink.

## Next session

1. Check the state below. Keep one SSH session open while confirming Ctrl-R
   selects an actual history entry in a fresh login. Skip if already verified.
2. Run the portability suite on the host. The sandbox blocked the private
   tmux socket. Fish secret loading passed. The separate Zsh test lacked Zsh.
3. Record the baseline in Git before the first update. Continue NIX-04 for
   at least four weeks, through 2027-01-19 or later. Test two updates, rollback,
   and a fresh fetch of locked inputs. The USTC source archive changes over time.
   Keep macOS on Homebrew during the trial. Revisit CLI migration and keeping
   Homebrew for casks only after evaluating the results.

```sh
cd ~/config
git status --short
home-manager generations
nix profile list
./bin/dotfiles status fish
python3 -B tests/test_runtime_portability.py
```

## Applying future package changes

Stage new Nix files so the Git-backed flake can see them. Run from `~/config`
in a shell with Nix daemon access. Inspect the build before switching.

```sh
home-manager build --flake ./nix#aucker@amadeus
home-manager switch --flake ./nix#aucker@amadeus
```
