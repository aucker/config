return {
	-- LSP
	{
		'neovim/nvim-lspconfig',
		dependencies = {
			'hrsh7th/cmp-nvim-lsp',
			"williamboman/mason.nvim",
			"williamboman/mason-lspconfig.nvim",
		},
		config = function()
			require('mason').setup()
			local capabilities = require('cmp_nvim_lsp').default_capabilities()
			local servers = {
				rust_analyzer = {
					cmd = { 'rust-analyzer' },
					settings = {
						['rust-analyzer'] = {
							-- Use Cargo defaults unless this session needs extra features.
							cargo = { features = vim.g.rust_analyzer_features },
							checkOnSave = true,
							check = { command = 'clippy' },
							imports = { group = { enable = false } },
							completion = { postfix = { enable = false } },
						},
					},
				},
				clangd = {
					cmd = { 'clangd', '--background-index', '--pch-storage=memory', '--clang-tidy' },
					filetypes = { 'c', 'cpp', 'cc', 'cuda', 'ino' },
				},
				bashls = { cmd = { 'bash-language-server', 'start' } },
				ruff = { cmd = { 'ruff', 'server' } },
				lua_ls = {
					cmd = { 'lua-language-server' },
					settings = {
						Lua = {
							diagnostics = { globals = { 'vim' } },
							workspace = {
								library = vim.api.nvim_get_runtime_file('', true),
								checkThirdParty = false,
							},
						},
					},
				},
			}
			for name, config in pairs(servers) do
				config.capabilities = capabilities
				vim.lsp.config(name, config)
				if vim.fn.executable(config.cmd[1]) == 1 then
					vim.lsp.enable(name)
				end
			end
			-- Keep newly installed Mason servers available without reviving ruff-lsp.
			require('mason-lspconfig').setup({ automatic_enable = { exclude = { 'ruff_lsp' } } })

			-- Global mappings.
			-- See `:help vim.diagnostic.*` for documentation on any of the below functions
			vim.keymap.set('n', '<leader>e', vim.diagnostic.open_float, { desc = 'Open diagnostic float' })
			vim.keymap.set('n', '<leader>q', vim.diagnostic.setloclist, { desc = 'Set diagnostic loclist' })

			-- Use LspAttach autocommand to only map the following keys
			-- after the language server attaches to the current buffer
			vim.api.nvim_create_autocmd('LspAttach', {
				group = vim.api.nvim_create_augroup('UserLspConfig', { clear = true }),
				callback = function(ev)
					vim.keymap.set('n', 'gD', vim.lsp.buf.declaration, { buffer = ev.buf, desc = 'Go to declaration' })
					vim.keymap.set('n', 'gd', vim.lsp.buf.definition, { buffer = ev.buf, desc = 'Go to definition' })
					vim.keymap.set('n', 'gi', vim.lsp.buf.implementation,
						{ buffer = ev.buf, desc = 'Go to implementation' })
					vim.keymap.set('n', '<C-k>', vim.lsp.buf.signature_help,
						{ buffer = ev.buf, desc = 'Show signature help' })
					vim.keymap.set('n', '<leader>wa', vim.lsp.buf.add_workspace_folder,
						{ buffer = ev.buf, desc = 'Add workspace folder' })
					vim.keymap.set('n', '<leader>wr', vim.lsp.buf.remove_workspace_folder,
						{ buffer = ev.buf, desc = 'Remove workspace folder' })
					vim.keymap.set('n', '<leader>wl', function()
						print(vim.inspect(vim.lsp.buf.list_workspace_folders()))
					end, { buffer = ev.buf, desc = 'List workspace folders' })
					vim.keymap.set('n', '<leader>r', vim.lsp.buf.rename, { buffer = ev.buf, desc = 'Rename symbol' })
					vim.keymap.set({ 'n', 'v' }, '<leader>a', vim.lsp.buf.code_action,
						{ buffer = ev.buf, desc = 'Code action' })
					vim.keymap.set('n', 'gr', vim.lsp.buf.references, { buffer = ev.buf, desc = 'Go to references' })
					vim.keymap.set('n', '<leader>f', function()
						vim.lsp.buf.format { async = true }
					end, { buffer = ev.buf, desc = 'Format buffer' })

					local client = vim.lsp.get_client_by_id(ev.data.client_id)

					-- Inlay hints: start disabled, toggle with <leader>i
					-- Use CursorHold to show hints only when cursor is idle,
					-- and hide them when moving, to reduce visual noise.
					if not client then return end
					if client.server_capabilities.inlayHintProvider then
						-- Start with hints OFF by default (less noise)
						vim.lsp.inlay_hint.enable(false, { bufnr = ev.buf })

						-- Toggle inlay hints with <leader>i
						vim.keymap.set('n', '<leader>i', function()
							local enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = ev.buf })
							vim.lsp.inlay_hint.enable(not enabled, { bufnr = ev.buf })
							if not enabled then
								vim.notify('Inlay hints ON', vim.log.levels.INFO)
							else
								vim.notify('Inlay hints OFF', vim.log.levels.INFO)
							end
						end, { buffer = ev.buf, desc = 'Toggle inlay hints' })

						-- "Peek" mode: show hints on CursorHold, hide on move
						-- Bind <leader>I (capital i) to enable peek mode for this buffer
						local peek_mode = false
						local buf_key = vim.fn.has('nvim-0.13') == 1 and 'buf' or 'buffer'
						local peek_group = vim.api.nvim_create_augroup('InlayHintPeek_' .. ev.buf, { clear = true })
						vim.keymap.set('n', '<leader>I', function()
							peek_mode = not peek_mode
							if peek_mode then
								vim.notify('Inlay hint PEEK mode ON (shows on idle)', vim.log.levels.INFO)
								vim.api.nvim_create_autocmd('CursorHold', {
									[buf_key] = ev.buf,
									group = peek_group,
									callback = function()
										vim.lsp.inlay_hint.enable(true, { bufnr = ev.buf })
									end,
								})
								vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI', 'InsertEnter' }, {
									[buf_key] = ev.buf,
									group = peek_group,
									callback = function()
										vim.lsp.inlay_hint.enable(false, { bufnr = ev.buf })
									end,
								})
							else
								vim.notify('Inlay hint PEEK mode OFF', vim.log.levels.INFO)
								vim.api.nvim_clear_autocmds({ group = peek_group, [buf_key] = ev.buf })
								vim.lsp.inlay_hint.enable(false, { bufnr = ev.buf })
							end
						end, { buffer = ev.buf, desc = 'Toggle inlay hint peek mode (idle-only)' })
					end

					-- Keep the existing colors elsewhere and allow Rust semantic highlights.
					if client.name ~= 'rust_analyzer' then
						if vim.lsp.semantic_tokens.enable then
							vim.lsp.semantic_tokens.enable(false, { bufnr = ev.buf, client_id = client.id })
						else
							client.server_capabilities.semanticTokensProvider = nil
						end
					end
				end,
			})
		end
	},
}
