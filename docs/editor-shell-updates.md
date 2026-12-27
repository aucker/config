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

## 3. Fish startup and prompt

- Skip shortcuts, prompt configuration and navigation integrations in scripts.
  Keep global PATH changes session-local on Linux. Check for tmux before
  launching it and use Autojump only as a fallback for Zoxide.
- The prompt uses your login name, Fish's path builtin and public Git prompt.
  It shows nonzero exit codes and duration for commands taking at least 2 s.
- All three Fish config tests passed, covering interactive and non-interactive
  startup, Git shortcuts, optional tools, failure status and timing.

## 4. Autoload Fish helpers

- Moved the ten inline functions to Fish's autoload directory. Scripts can
  still call them. A resolved path fallback supports existing per-file links.
- `d` now understands linked worktrees and leaves the directory alone outside
  a repository. `countdown` passes arguments directly and propagates failures.
- Checked syntax for all Fish files. Four Fish config tests passed, including
  a symlinked config, paths with spaces, literal shell punctuation, invalid
  countdown input and failed commands.

## 5. On-demand Fish credential lookup

- The default Keychain lookup runs only for `claude`, isolated in a child
  process. Inherited tokens and explicit local mappings still take precedence.
  See [secret loading](secrets.md) for programs that bypass Fish functions.
- Five Fish config tests and `bash tests/test-secret-loading.sh` passed.
  Offline fixtures verified argument and exit code forwarding, locked stores,
  inherited values, and no default token export to the parent shell.

## 6. Language servers and Rust formatting

- Migrated Python to native Ruff. Configure executables through PATH after
  Mason initializes, skip missing tools and preserve other Mason integrations.
  Left native hover and omnifunc setup to Neovim.
- Corrected the Rust check-on-save type, kept Clippy, enabled Rust semantic
  highlighting and made all-features analysis opt-in per session. See the
  [Neovim guide](../packages/nvim/README.md#language-servers).
- A one-line Rust fixture exposed a suppressed invalid range in the old save
  path. Prefer the attached rust-analyzer formatter, with rust.vim as fallback.
  A real offline Cargo fixture attached and saved without that error. The
  offline tests cover optional server selection and all three formatter paths.
  Ruff and bash-language-server were unavailable for live attachment tests.

## 7. Split Neovim into modules

- Reduced `init.lua` to leader setup, module discovery, plugin bootstrap and
  loading. Separated options, mappings, autocommands and seven plugin groups.
  The bootstrap reports a failed clone directly.
- The offline startup test follows an individual symlink with a clean config
  directory. Verified startup with copies of the installed plugins and checked
  that file search, hex commands and clipboard helpers remain available.

## 8. Syntax plugins and Treesitter compatibility

- Removed the redundant TOML plugin and lock entry. Kept the Fish and
  Markdown plugins for their extra editing behavior. Kept Lightline, cmp
  and signature help to preserve the existing workflow.
- Pinned Treesitter explicitly to the working legacy API. The standalone
  CLI needed for the incompatible rewrite is absent. The [migration
  notes](../packages/nvim/README.md#treesitter-compatibility) describe the
  remaining work. No new system dependency was installed.
- Checked the lockfile against plugin specs. A headless session with installed
  plugin copies verified native TOML syntax and comments, Lua Treesitter
  highlighting and indentation, and Rust attachment and format-on-save.

## 9. Installer coverage and final validation

- Added 11 Fish functions and 10 Lua modules to the managed-file fixture.
  The first installer run detected 62 macOS links against 41 expected.
  The updated fixture checks every new link, its destination and its removal.
- `bash tests/test-dotfiles.sh` passed for macOS, Linux and WSL profiles in
  temporary targets. Linux and WSL were simulated on macOS.
- `python3 -B tests/test_runtime_portability.py` passed 19 tests. The private
  tmux socket and live Rust watcher checks required running outside the sandbox.
- `bash tests/test-secret-loading.sh` passed with fake Keychain and pass tools.
  `tests/test_config_validation.py` passed 9 tests and `tests/validate_configs.py`
  passed all supported formats using Python 3.13 and the pinned PyYAML in
  a temporary environment.
- A fresh Fish session with the installed fzf used its Ctrl-R widget and the
  new Ctrl-Z command. The autoloaded functions resolved through the config link.
- In an isolated home, 30 alternating timed runs per version after two warmups
  gave median `fish -c true` times of 26.93 ms before and 20.00 ms after.
  `fish -i -c true` was effectively unchanged at 38.59 vs 38.91 ms. A dummy
  inherited token excluded Keychain latency and tmux startup was disabled.
  These measurements do not include drawing a terminal prompt.

## 10. Local installation and review

The dry run listed only the 21 new links and their plugin directory.
`./bin/dotfiles install fish nvim` added them to the existing user installation.
`./bin/dotfiles status fish nvim` reported Fish 19/19 and Neovim 14/14 with
zero missing links and zero conflicts. A second dry run listed no changes.
Existing processes were left running. Start a fresh Fish or Neovim process to
use the new configuration.

| Step | Commit | Review focus |
| --- | --- | --- |
| 1 | `2178030` | Ctrl-R, Ctrl-Z and Git autostash |
| 2 | `a243a5c` | Neovim hooks and deprecated APIs |
| 3 | `468788c` | Shell startup and prompt |
| 4 | `f5fecf9` | Autoloaded helpers and command arguments |
| 5 | `76aaf7a` | Scope of the default Keychain lookup |
| 6 | `5244fa0` | Rust features, formatting and native Ruff |
| 7 | `6e5f489` | Lua module layout |
| 8 | `e9ea5ec` | Native TOML and Treesitter pin |
| 9 | `d6267d6` | Stow inventory and validation results |
