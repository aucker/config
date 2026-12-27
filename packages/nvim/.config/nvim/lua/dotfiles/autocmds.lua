--- except in Rust where the rule is 100 characters
local rust_columns = vim.api.nvim_create_augroup('rust_columns', { clear = true })
vim.api.nvim_create_autocmd('Filetype', {
	pattern = 'rust',
	group = rust_columns,
	command = 'setlocal colorcolumn=100'
})

-- highlight yanked text
vim.api.nvim_create_autocmd('TextYankPost', {
	pattern = '*',
	callback = require('dotfiles.compat').highlight_yank,
})
-- Automatically create parent directories when saving a file
vim.api.nvim_create_autocmd('BufWritePre', {
    pattern = '*',
    callback = function(event)
        if event.match:match('^%w+://') then
            return
        end
        local file = vim.uv.fs_realpath(event.match) or event.match
        vim.fn.mkdir(vim.fn.fnamemodify(file, ':h'), 'p')
    end,
})
-- jump to last edit position on opening file
vim.api.nvim_create_autocmd('BufReadPost', {
	pattern = '*',
	callback = function(ev)
		if vim.fn.line("'\"") > 1 and vim.fn.line("'\"") <= vim.fn.line("$") then
			-- except for in git commit messages
			-- https://stackoverflow.com/questions/31449496/vim-ignore-specifc-file-in-autocommand
			if not vim.fn.expand('%:p'):find('.git', 1, true) then
				vim.cmd('exe "normal! g\'\\""')
			end
		end
	end
})
-- prevent accidental writes to buffers that shouldn't be edited
local readonly_files = vim.api.nvim_create_augroup('readonly_files', { clear = true })
vim.api.nvim_create_autocmd('BufRead', {
	pattern = '*.orig',
	group = readonly_files,
	callback = function()
		vim.opt_local.readonly = true
	end
})
vim.api.nvim_create_autocmd('BufRead', {
	pattern = '*.pacnew',
	group = readonly_files,
	callback = function()
		vim.opt_local.readonly = true
	end
})
-- correctly classify mutt buffers
local email = vim.api.nvim_create_augroup('email', { clear = true })
vim.api.nvim_create_autocmd({ 'BufNewFile', 'BufRead' }, {
	pattern = '/tmp/mutt*',
	group = email,
	command = 'setfiletype mail',
})
-- also, produce "flowed text" wrapping
-- https://brianbuccola.com/line-breaks-in-mutt-and-vim/
vim.api.nvim_create_autocmd('Filetype', {
	pattern = 'mail',
	group = email,
	command = 'setlocal formatoptions+=w',
})
-- shorter columns in text because it reads better that way
local text = vim.api.nvim_create_augroup('text', { clear = true })
for _, pat in ipairs({ 'text', 'markdown', 'mail', 'gitcommit' }) do
	vim.api.nvim_create_autocmd('Filetype', {
		pattern = pat,
		group = text,
		command = 'setlocal spell tw=72 colorcolumn=73',
	})
end
--- tex has so much syntax that a little wider is ok
vim.api.nvim_create_autocmd('Filetype', {
	pattern = 'tex',
	group = text,
	command = 'setlocal spell tw=80 colorcolumn=81',
})
