vim.o.termguicolors = true

-- never ever folding
vim.opt.foldenable = false
vim.opt.foldmethod = 'manual'
vim.opt.foldlevelstart = 99
-- keep more context on screen while scrolling
vim.opt.scrolloff = 2
-- never show me line breaks if they're not there
vim.opt.wrap = false
-- always draw sign column. prevents buffer moving when adding/deleting sign
vim.opt.signcolumn = 'yes'
-- sweet sweet relative line numbers
vim.opt.relativenumber = true
-- and show the absolute line number for the current line
vim.opt.number = true
-- keep current content top + left when splitting
vim.opt.splitright = true
vim.opt.splitbelow = true
-- infinite undo!
-- NOTE: ends up in ~/.local/state/nvim/undo/
vim.opt.undofile = true
--" Decent wildmenu
-- in completion, when there is more than one match,
-- list all matches, and only complete to longest common match
vim.opt.wildmode = 'list:longest'
-- when opening a file with a command (like :e),
-- don't suggest files like there:
vim.opt.wildignore = '.hg,.svn,*~,*.png,*.jpg,*.gif,*.min.js,*.swp,*.o,vendor,dist,_site'

-- tabs: go big or go home: NO!
vim.opt.expandtab = false -- I am back tabs, use formatter do spaces for me
vim.opt.shiftwidth = 4    -- Number of spaces for an indent level
vim.opt.tabstop = 4       -- Number of spaces a \t character *looks like*
vim.opt.softtabstop = 4   -- Number of spaces Tab key inserts/deletes

-- case-insensitive search/replace
vim.opt.ignorecase = true
-- unless uppercase in search term
vim.opt.smartcase = true
-- never ever make my terminal beep
vim.opt.vb = true
-- more useful diffs (nvim -d)
--- by ignoring whitespace
vim.opt.diffopt:append('iwhite')
--- and using a smarter algorithm
--- https://vimways.org/2018/the-power-of-diff/
--- https://stackoverflow.com/questions/32365271/whats-the-difference-between-git-diff-patience-and-git-diff-histogram
--- https://luppeng.wordpress.com/2020/10/10/when-to-use-each-of-the-git-diff-algorithms/
vim.opt.diffopt:append('algorithm:histogram')
vim.opt.diffopt:append('indent-heuristic')
-- show a column at 80 characters as a guide for long lines
vim.opt.colorcolumn = '80'
-- show more hidden characters
-- also, show tabs nicer (like VSCode/Zed)
vim.opt.list = true
vim.opt.listchars = {
	tab = '│ ', -- elegant vertical bar for tabs (looks like indent guides)
	nbsp = '␣', -- visible non-breaking space
	extends = '›', -- sleeker right indicator
	precedes = '‹', -- sleeker left indicator
	trail = '·', -- subtle middle-dot for trailing spaces instead of a large bullet
	-- space = '·',  -- uncomment if you want all spaces to be tiny dots like VSCode
}

-- Use system clipboard in nvim
vim.opt.clipboard = "unnamedplus"

-- Integrate python in nvim
local python = vim.fn.expand('~/.venvs/nvim/bin/python')
if vim.fn.executable(python) == 1 then
    vim.g.python3_host_prog = python
end

-- Allow virtual text
vim.diagnostic.config({ virtual_text = true, virtual_lines = false })
