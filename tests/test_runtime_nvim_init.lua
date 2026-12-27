-- Exercise the real config without cloning or executing third-party plugins.
if vim.fn.has('nvim-0.11') == 0 then return end
local config = vim.env.DOTFILES_TEST_REPO .. '/packages/nvim/.config/nvim'
vim.opt.rtp:prepend(config)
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
dofile(config .. '/init.lua')
assert(#vim.api.nvim_get_autocmds({ event = 'BufWritePre' }) == before + 1)
local target = vim.fn.stdpath('data') .. '/sample dir/nested/file'
vim.cmd('silent write ' .. vim.fn.fnameescape(target))
assert(vim.fn.filereadable(target) == 1, 'save did not create parents')
assert(plugins['RaafatTurki/hex.nvim'])
plugins['itchyny/lightline.vim'].config()
assert(vim.fn.LightlineFilename():match('file$'))
