return {
	-- treesitter
	{
		"nvim-treesitter/nvim-treesitter",
		build = ":TSUpdate",
		config = function()
			require("nvim-treesitter.configs").setup({
				ensure_installed = { "c", "lua", "vim", "vimdoc", "query", "rust", "python", "bash", "markdown" },
				sync_install = false,
				highlight = { enable = true },
				indent = { enable = true },
			})
			require('dotfiles.compat').fix_treesitter_downcase()
		end
	},
}
