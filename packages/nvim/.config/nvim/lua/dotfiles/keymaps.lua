-- quick-open
vim.keymap.set('', '<C-p>', '<cmd>Files<cr>')
-- search buffers
vim.keymap.set('n', '<leader>;', '<cmd>Buffers<cr>', { desc = 'Search buffers' })
-- quick-save
vim.keymap.set('n', '<leader>w', '<cmd>w<cr>', { desc = 'Quick save' })
-- make missing : less annoying
vim.keymap.set('n', ';', ':')
-- Ctrl+j and Ctrl+k as Esc (consolidated for all modes)
local escape_modes = { "n", "i", "v", "s", "x", "c", "o", "l", "t" }
local opts = { silent = true }
vim.keymap.set(escape_modes, '<C-j>', '<Esc>', opts)
-- Ctrl-j is a little awkward unfortunately:
-- https://github.com/neovim/neovim/issues/5916
-- So we also map Ctrl+k
vim.keymap.set(escape_modes, '<C-k>', '<Esc>', opts)
-- Ctrl+h to stop searching
vim.keymap.set('v', '<C-h>', '<cmd>nohlsearch<cr>')
vim.keymap.set('n', '<C-h>', '<cmd>nohlsearch<cr>')
-- Jump to start and end of line using the home row keys
vim.keymap.set('', 'H', '^')
vim.keymap.set('', 'L', '$')
-- Use Neovim's clipboard provider (macOS, Wayland, X11, or a user override).
vim.keymap.set('n', '<leader>p', function()
	require('dotfiles.clipboard').paste_after_line()
end, { desc = 'Paste from clipboard' })
vim.keymap.set('n', '<leader>c', function()
	require('dotfiles.clipboard').copy_buffer()
end, { desc = 'Copy buffer to clipboard' })
-- <leader><leader> toggles between buffers
vim.keymap.set('n', '<leader><leader>', '<c-^>', { desc = 'Toggle between buffers' })
-- <leader>, shows/hides hidden characters, this works with list chars
vim.keymap.set('n', '<leader>,', ':set invlist<cr>', { desc = 'Toggle hidden characters' })
-- Helper function for search centering
local function center_search(key)
	return key .. 'zz'
end

-- always center search results
local search_keys = { 'n', 'N', '*', '#', 'g*' }
for _, key in ipairs(search_keys) do
	vim.keymap.set('n', key, center_search(key), { silent = true })
end
-- "very magic" (less escaping needed) regexes by default
vim.keymap.set('n', '?', '?\\v')
vim.keymap.set('n', '/', '/\\v')
vim.keymap.set('c', '%s/', '%sm/')
-- open new file adjacent to current file
vim.keymap.set('n', '<leader>o', ':e <C-R>=expand("%:p:h") . "/" <cr>', { desc = 'Open file in current directory' })
-- no arrow keys --- force yourself to use the home row
vim.keymap.set('n', '<up>', '<nop>')
vim.keymap.set('n', '<down>', '<nop>')
vim.keymap.set('i', '<up>', '<nop>')
vim.keymap.set('i', '<down>', '<nop>')
vim.keymap.set('i', '<left>', '<nop>')
vim.keymap.set('i', '<right>', '<nop>')
-- let the left and right arrows be useful: they can switch buffers
vim.keymap.set('n', '<left>', ':bp<cr>')
vim.keymap.set('n', '<right>', ':bn<cr>')
-- make j and k move by visual line, not actual line, when text is soft-wrapped
vim.keymap.set('n', 'j', 'gj')
vim.keymap.set('n', 'k', 'gk')
-- handy keymap for replacing up to next _ (like in variable names)
vim.keymap.set('n', '<leader>m', 'ct_', { desc = 'Change to next underscore' })
-- F1 is pretty close to Esc, so you probably meant Esc
vim.keymap.set('', '<F1>', '<Esc>')
vim.keymap.set('i', '<F1>', '<Esc>')
-- Global search in project with Ripgrep
vim.keymap.set('n', '<leader>s', ':Rg ', { desc = 'Global search with ripgrep' })
