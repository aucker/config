local compat = dofile(vim.env.DOTFILES_TEST_REPO .. '/packages/nvim/.config/nvim/lua/dotfiles/compat.lua')

vim.api.nvim_create_autocmd('TextYankPost', { callback = compat.highlight_yank })
vim.api.nvim_buf_set_lines(0, 0, -1, false, { 'yank fixture' })
vim.cmd.normal({ '"ayy', bang = true })
assert(vim.fn.getreg('a') == 'yank fixture\n', 'line yank failed')
local messages = vim.api.nvim_exec2('messages', { output = true }).output
assert(not messages:find('vim.hl.on_yank', 1, true), 'yank used the deprecated highlight API')

if vim.fn.has('nvim-0.12') == 1 then
    compat.fix_treesitter_downcase()
    local source = 'local VALUE = 1'
    local parser = vim.treesitter.get_string_parser(source, 'lua')
    local query = vim.treesitter.query.parse('lua', [[
        ((identifier) @language
          (#eq? @language "VALUE")
          (#set! @language marker "keep")
          (#downcase! @language))
    ]])
    local _, _, metadata = query:iter_matches(parser:parse()[1]:root(), source)()
    assert(metadata and metadata[1].text == 'value', 'captured text was not lowercased')
    assert(metadata[1].marker == 'keep', 'existing capture metadata was lost')
end
