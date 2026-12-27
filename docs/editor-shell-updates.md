# Neovim and Fish maintenance log

Each numbered step corresponds to a local commit. The tests use disposable
directories and fake credential backends.

## 1. Fish bindings and Git pulls

- Ctrl-Z resumes a job using current Fish redirection. Ctrl-R uses the bundled
  fzf history widget when available and retains Fish's binding otherwise.
- `gah` expands to `git pull --rebase --autostash`. Git owns the temporary
  stash, so a clean pull cannot pop an unrelated entry.
- Checked the bindings with missing, older and current-style fzf fixtures in
  `python3 -B tests/test_runtime_portability.py FishConfigTests`.
