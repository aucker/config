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

## 2. Neovim startup and deprecated APIs

- Removed duplicate save and hex setup, obsolete paste handling, and overrides
  of native diagnostic navigation. Updated the filesystem and Lightline APIs.
  Inlay autocommands select the buffer field by Neovim version.
- Kept binary detection on first read, enabled buffer completion after three
  characters as a fallback, and made the Python venv and proximity sort optional.
  The Rust column guide now applies locally.
- Ran the Neovim compatibility tests including a nested save, duplicate plugin
  detection and Lightline filename resolution. Opened a Lua file headlessly
  with a temporary copy of the installed plugins on Neovim 0.13.
