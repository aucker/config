# Neovim Configuration

### Directory Layout
```
packages/nvim/
├── .config/
│   └── nvim/
│       ├── init.lua             # Leader, module loading and lazy.nvim bootstrap
├── lazy-lock.json       # Plugin revisions
└── lua/dotfiles/
    ├── options.lua
    ├── keymaps.lua
    ├── autocmds.lua
    ├── clipboard.lua
    ├── compat.lua
    └── plugins/         # UI, editor, Git, LSP, completion, Treesitter, languages
```

### Plugin Installation
- **Plugin Manager:** This configuration uses [lazy.nvim](https://github.com/folke/lazy.nvim) to manage plugins.
- **Installation:**
  1. Ensure `git` is installed as it’s required for cloning.
  2. `lazy.nvim` is automatically installed in `nvim` data directory if not found.

### Common Keybindings
- `Space`: Leader key.
- `Ctrl + p`: Open files using FZF.
- `Leader + ;`: Search buffers.
- `Leader + w`: Quick save.
- `Ctrl + j` / `Ctrl + k`: Act as Escape; an attached LSP can override normal-mode `Ctrl + k` for signature help.
- `Ctrl + h`: Stops searching (highlights).
- `Leader + o`: Open new file adjacent to current.
- `Leader + ,`: Toggle hidden characters.

### Additional Features
- **LSP Support**: Multi-language support with auto-configuration.
- **Diagnostics**: Integrated diagnostics with virtual text.
- **Miscellaneous**: Clipboards integration and enhanced navigation.

### Setup and validation

Install using `./bin/dotfiles install nvim` from the repository root. First
launch can download lazy.nvim and plugins; installing links does not install
language servers, external tools, or clipboard utilities.

The clipboard mappings use Neovim's native `+` register/provider. macOS,
Wayland, X11, and user-supplied providers can be selected by Neovim; install
the tools required by your graphical session. `Leader + c` copies the whole
buffer, and `Leader + p` inserts clipboard lines after the current line. An
empty clipboard or missing provider leaves the buffer unchanged; a missing
provider produces a warning. See [bootstrap dependencies](../../docs/bootstrap.md#application-dependencies-and-limitations).
The [format validator](../../docs/validation.md#configuration-formats) compiles
`init.lua` without executing its plugin bootstrap. Passing that check does not
verify plugin or language-server runtime behavior.


### Language servers

Use Neovim 0.11.3 or newer. Mason's bin directory and PATH supply the
executables. Python uses native `ruff server` when `ruff` is available.
The old `ruff-lsp` is excluded from Mason auto-enable. Bash uses
`bash-language-server`. Missing programs are skipped at startup.

Rust uses Cargo's default features and runs Clippy on save. For an individual
workspace, launch with `nvim --cmd "let g:rust_analyzer_features = 'all'"`
or pass a list of feature names instead. Rust keeps semantic highlights.
On save, the attached rust-analyzer formats synchronously. Without a formatting
client the existing Rust plugin runs rustfmt if available. Manual `:RustFmt`
is still available.

### Treesitter compatibility

The lockfile and plugin specification retain the legacy `master` implementation.
Its parser installer, indent module and capture-list workaround belong together.
A branch change alone would break startup. The [upstream migration
instructions](https://github.com/nvim-treesitter/nvim-treesitter#quickstart)
require Neovim 0.12+, the standalone tree-sitter CLI 0.26.1+, a C compiler,
curl and tar. The runtime library alone cannot build parsers.

When all hosts meet those requirements, migrate the installer and queries,
enable native `vim.treesitter.start()` for supported filetypes and update
indentation before dropping the legacy workaround. Verify Lua, Rust and
Markdown injections and refresh the lockfile together. TOML uses the syntax
and filetype support shipped with Neovim.
