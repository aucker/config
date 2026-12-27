return {
	-- main color scheme
	{
		"wincent/base16-nvim",
		lazy = false, -- load at start
		priority = 1000, -- load first
		config = function()
			vim.cmd([[colorscheme gruvbox-dark-hard]])
			-- vim.cmd([[colorscheme base16-gruvbox-dark-hard]])
			vim.o.background = 'dark'

			-- Disable italics globally (except for comments)
			-- This robustly strips italics from all Treesitter capture groups (@keyword, @type, etc.)
			-- regardless of how deeply the colorscheme links them!
			for name, hl in pairs(vim.api.nvim_get_hl(0, {})) do
				local is_comment = name:match("Comment") or name:match("comment")
				if hl.italic and not is_comment then
					hl.italic = false
					vim.api.nvim_set_hl(0, name, hl)
				end
			end

			-- XXX: hi Normal ctermbg=NONE
			--
			-- Make comments more prominent -- they are important.
			-- local bools = vim.api.nvim_get_hl(0, { name = 'Boolean' })
			-- vim.api.nvim_set_hl(0, 'Comment', bools)

			-- Make it clearly visible which argument we're at.
			local marked = vim.api.nvim_get_hl(0, { name = 'PMenu' })
			vim.api.nvim_set_hl(0, 'LspSignatureActiveParameter',
				{ fg = marked.fg, bg = marked.bg, ctermfg = marked.ctermfg, ctermbg = marked.ctermbg, bold = true })

			-- Style inlay hints to be subtle: dim fg, italic, no background
			-- So they feel like annotations, not actual code
			local comment_hl = vim.api.nvim_get_hl(0, { name = 'Comment' })
			vim.api.nvim_set_hl(0, 'LspInlayHint', {
				fg = comment_hl.fg,
				bg = nil,
				italic = true,
				ctermfg = comment_hl.ctermfg,
			})
			-- XXX
			-- Would be nice to customize the highlighting of warnings and the like to make
			-- them less glaring. But alas
			-- https://github.com/nvim-lua/lsp_extensions.nvim/issues/21
			-- call Base16hi("CocHintSign", g:base16_gui03, "", g:base16_cterm03, "", "", "")
		end
	},
	-- Status line
	{
		'itchyny/lightline.vim',
		lazy = false, -- also load at start since it's UI
		config = function()
			-- no need to also show mode in cmd line when we have bar
			vim.o.showmode = false
			vim.g.lightline = {
				active = {
					left = {
						{ 'mode' },
						{ 'readonly', 'filename', 'modified' }
					},
					right = {
						{ 'lineinfo' },
						{ 'percent' },
						{ 'fileencoding', 'filetype' }
					},
				},
				component_function = {
					filename = 'LightlineFilename'
				},
			}
			function LightlineFilenameInLua(opts)
				if vim.fn.expand('%:t') == '' then
					return '[No Name]'
				else
					return vim.fn.getreg('%')
				end
			end

			-- https://github.com/itchyny/lightline.vim/issues/657
			vim.cmd([[
				function! g:LightlineFilename()
					return v:lua.LightlineFilenameInLua()
				endfunction
				]])
		end
	},
}
