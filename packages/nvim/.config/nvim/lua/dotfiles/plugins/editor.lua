return {
	-- quick navigation
	{
		'https://codeberg.org/andyg/leap.nvim',
		event = "VeryLazy",
		config = function()
			local function map(modes, lhs, rhs, desc)
				vim.keymap.set(modes, lhs, rhs, { silent = true, desc = desc })
			end

			map({ 'n', 'x', 'o' }, 's', '<Plug>(leap-forward)', 'Leap forward')
			map({ 'n', 'x', 'o' }, 'S', '<Plug>(leap-backward)', 'Leap backward')
			map({ 'n', 'x', 'o' }, 'gs', '<Plug>(leap-from-window)', 'Leap from window')
		end
	},
	-- better %
	{
		'andymass/vim-matchup',
		event = "VeryLazy",
		config = function()
			vim.g.matchup_matchparen_offscreen = { method = "popup" }
		end
	},
	-- auto-cd to root of git project
	{
		'notjedi/nvim-rooter.lua',
		event = "VeryLazy",
		config = function()
			require('nvim-rooter').setup()
		end
	},
	-- fzf support for ^p
	{
		'junegunn/fzf.vim',
		dependencies = {
			{ 'junegunn/fzf', dir = '~/.fzf', build = './install --all' },
		},
		config = function()
			-- stop putting a giant window over my editor
			vim.g.fzf_layout = { down = '~20%' }
			-- when using :Files, pass the file list through
			--
			--   https://github.com/jonhoo/proximity-sort
			--
			-- to prefer files closer to the current file.
			local function list_cmd()
				local base = vim.fn.fnamemodify(vim.fn.expand('%'), ':h:.')
				if base == '.' or vim.fn.executable('proximity-sort') == 0 then
					-- if there is no current file,
					-- proximity-sort can't do its thing
					return 'fd --hidden --type file --follow'
				else
					return vim.fn.printf('fd --hidden --type file --follow | proximity-sort %s',
						vim.fn.shellescape(vim.fn.expand('%')))
				end
			end

			vim.api.nvim_create_user_command('Files', function(arg)
				vim.fn['fzf#vim#files'](arg.qargs, { source = list_cmd(), options = '--scheme=path --tiebreak=index' },
					arg.bang)
			end, { bang = true, nargs = '?', complete = "dir" })
		end
	},
	-- Hex Editor
	{
		'RaafatTurki/hex.nvim',
		event = 'BufReadPre', -- detect binary files before reading them
		cmd = { 'HexDump', 'HexAssemble', 'HexToggle' },
		opts = {},
	},
}
