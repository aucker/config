return {
	{
		'lewis6991/gitsigns.nvim',
		event = { 'BufReadPre', 'BufNewFile' },
		opts = {
			on_attach = function(bufnr)
				local signs = require('gitsigns')
				local function map(lhs, rhs, desc)
					vim.keymap.set('n', lhs, rhs, { buffer = bufnr, desc = desc })
				end

				map(']c', function()
					if vim.wo.diff then
						vim.cmd.normal({ ']c', bang = true })
						return
					end
					signs.nav_hunk('next')
				end, 'Next change')
				map('[c', function()
					if vim.wo.diff then
						vim.cmd.normal({ '[c', bang = true })
						return
					end
					signs.nav_hunk('prev')
				end, 'Previous change')
				map('<leader>gp', signs.preview_hunk, 'Preview Git hunk')
				map('<leader>gb', function()
					signs.blame_line({ full = true })
				end, 'Blame line (full commit)')
				map('<leader>gB', signs.toggle_current_line_blame, 'Toggle inline Git blame')
				map('<leader>gd', signs.diffthis, 'Diff this file')
				map('<leader>gs', signs.stage_hunk, 'Stage Git hunk')
				map('<leader>gr', signs.reset_hunk, 'Reset Git hunk')
			end,
		},
	},
}
