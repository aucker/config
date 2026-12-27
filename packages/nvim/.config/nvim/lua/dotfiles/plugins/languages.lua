return {
	-- language support
	-- terraform
	{
		'hashivim/vim-terraform',
		ft = { "terraform" },
	},
	-- svelte
	{
		'evanleck/vim-svelte',
		ft = { "svelte" },
	},
	-- toml
	{
		'cespare/vim-toml',
		ft = { "toml" },
	},
	-- yaml
	{
		"cuducos/yaml.nvim",
		ft = { "yaml" },
		dependencies = {
			"nvim-treesitter/nvim-treesitter",
		},
	},
	-- rust
	{
		'rust-lang/rust.vim',
		ft = { "rust" },
		config = function()
			-- Use a single formatter. rust.vim still supplies :RustFmt and the fallback.
			vim.g.rustfmt_autosave = 0
			vim.api.nvim_create_autocmd('BufWritePre', {
				group = vim.api.nvim_create_augroup('rust_formatting', { clear = true }),
				pattern = '*.rs',
				callback = function(ev)
					local clients = vim.lsp.get_clients({
						bufnr = ev.buf, name = 'rust_analyzer', method = 'textDocument/formatting',
					})
					if clients[1] then
						vim.lsp.buf.format({ bufnr = ev.buf, id = clients[1].id, timeout_ms = 2000 })
					elseif vim.fn.executable('rustfmt') == 1 then
						vim.fn['rustfmt#Format']()
					end
				end,
			})
			vim.g.rustfmt_emit_files = 1
			vim.g.rustfmt_fail_silently = 0
			if vim.fn.executable('pbcopy') == 1 then
				vim.g.rust_clip_command = 'pbcopy'
			end
		end
	},
	-- fish
	{
		'khaveesh/vim-fish-syntax',
		ft = { "fish" },
	},
	-- markdown
	{
		'plasticboy/vim-markdown',
		ft = { "markdown" },
		dependencies = {
			'godlygeek/tabular',
		},
		config = function()
			-- never ever fold!
			vim.g.vim_markdown_folding_disabled = 1
			-- support front-matter in .md files
			vim.g.vim_markdown_frontmatter = 1
			-- 'o' on a list item should insert at same level
			vim.g.vim_markdown_new_list_item_indent = 0
			-- don't add bullets when wrapping:
			-- https://github.com/preservim/vim-markdown/issues/232
			vim.g.vim_markdown_auto_insert_bullets = 0
		end
	},
}
