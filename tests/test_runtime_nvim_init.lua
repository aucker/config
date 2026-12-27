-- Exercise the real config without cloning or executing third-party plugins.
if vim.fn.has('nvim-0.11') == 0 then return end
local config = vim.env.DOTFILES_TEST_REPO .. '/packages/nvim/.config/nvim'
local link = vim.fn.stdpath('data') .. '/init.lua'
vim.fn.mkdir(vim.fn.stdpath('data') .. '/lazy/lazy.nvim', 'p')
local plugins = {}
package.loaded.lazy = {
    setup = function(specs)
        for _, spec in ipairs(specs) do
            assert(not plugins[spec[1]], 'duplicate plugin ' .. spec[1])
            plugins[spec[1]] = spec
        end
    end,
}

local before = #vim.api.nvim_get_autocmds({ event = 'BufWritePre' })
assert(vim.uv.fs_symlink(config .. '/init.lua', link))
dofile(link)
assert(#vim.api.nvim_get_autocmds({ event = 'BufWritePre' }) == before + 1)
local target = vim.fn.stdpath('data') .. '/sample dir/nested/file'
vim.cmd('silent write ' .. vim.fn.fnameescape(target))
assert(vim.fn.filereadable(target) == 1, 'save did not create parents')
assert(plugins['RaafatTurki/hex.nvim'])
local ts = plugins['nvim-treesitter/nvim-treesitter']
local lock = vim.json.decode(table.concat(vim.fn.readfile(config .. '/lazy-lock.json'), '\n'))
assert(ts.branch == lock['nvim-treesitter'].branch and ts.pin and not ts.lazy)
assert(not plugins['cespare/vim-toml'] and not lock['vim-toml'])
assert(#vim.api.nvim_get_runtime_file('syntax/toml.vim', false) > 0)
plugins['itchyny/lightline.vim'].config()
assert(vim.fn.LightlineFilename():match('file$'))

-- Simulate a PATH with Ruff and rust-analyzer but no other language servers.
local configs, enabled = {}, {}
package.loaded.mason = { setup = function() end }
package.loaded['mason-lspconfig'] = { setup = function(opts)
    assert(vim.tbl_contains(opts.automatic_enable.exclude, 'ruff_lsp'))
end }
package.loaded.cmp_nvim_lsp = { default_capabilities = function() return {} end }
vim.lsp.config = function(name, opts) configs[name] = opts end
vim.lsp.enable = function(name) enabled[name] = true end
vim.fn.executable = function(name)
    return (name == 'ruff' or name == 'rust-analyzer') and 1 or 0
end
plugins['neovim/nvim-lspconfig'].config()
assert(vim.deep_equal(enabled, { ruff = true, rust_analyzer = true }))
assert(vim.deep_equal(configs.ruff.cmd, { 'ruff', 'server' }))
local rust = configs.rust_analyzer.settings['rust-analyzer']
assert(rust.checkOnSave == true and rust.check.command == 'clippy')
assert(rust.cargo.features == nil)
vim.g.rust_analyzer_features = 'all'
plugins['neovim/nvim-lspconfig'].config()
assert(configs.rust_analyzer.settings['rust-analyzer'].cargo.features == 'all')

plugins['rust-lang/rust.vim'].config()
assert(vim.g.rustfmt_autosave == 0)
local get_clients = vim.lsp.get_clients
local formatted, fallback = 0, 0
local clients = { { id = 42 } }
vim.lsp.get_clients = function(opts)
    assert(opts.name == 'rust_analyzer' and opts.method == 'textDocument/formatting')
    return clients
end
vim.lsp.buf.format = function(opts)
    assert(opts.id == 42 and not opts.async)
    formatted = formatted + 1
end
vim.fn['rustfmt#Format'] = function() fallback = fallback + 1 end
local function save_rust()
    vim.api.nvim_exec_autocmds('BufWritePre', { pattern = target .. '.rs' })
end
save_rust()
clients = {}
save_rust() -- no rustfmt available
vim.fn.executable = function(name) return name == 'rustfmt' and 1 or 0 end
save_rust()
assert(formatted == 1 and fallback == 1)
vim.lsp.get_clients = get_clients
