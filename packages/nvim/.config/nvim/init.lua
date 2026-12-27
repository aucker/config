-- always set leader first!
vim.keymap.set("n", "<Space>", "<Nop>", { silent = true })
vim.g.mapleader = " "

-- Resolve per-file Stow links so new modules work before the next restow.
local source = debug.getinfo(1, 'S').source:sub(2)
local root = vim.fn.fnamemodify(vim.fn.resolve(source), ':p:h')
package.path = package.path .. ';' .. root .. '/lua/?.lua'

require('dotfiles.options')
require('dotfiles.keymaps')
require('dotfiles.autocmds')

-- first, grab the manager
-- https://github.com/folke/lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
	local output = vim.fn.system({
		"git",
		"clone",
		"--filter=blob:none",
		"https://github.com/folke/lazy.nvim.git",
		"--branch=stable", -- latest stable release
		lazypath,
	})
	if vim.v.shell_error ~= 0 then
		error('Failed to bootstrap lazy.nvim: ' .. output)
	end
end
vim.opt.rtp:prepend(lazypath)

local specs = {}
for _, module in ipairs({ 'ui', 'editor', 'git', 'lsp', 'treesitter', 'completion', 'languages' }) do
	vim.list_extend(specs, require('dotfiles.plugins.' .. module))
end
require('lazy').setup(specs)
