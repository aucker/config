local M = {}

function M.highlight_yank()
    local highlight = vim.hl and vim.hl.hl_op or vim.highlight.on_yank
    highlight({ timeout = 500 })
end

function M.fix_treesitter_downcase()
    if vim.fn.has('nvim-0.12') == 0 then
        return
    end

    -- The pinned nvim-treesitter master directive expects a single node.
    -- Since Neovim 0.12 each capture holds a list of nodes.
    vim.treesitter.query.add_directive('downcase!', function(match, _, source, predicate, metadata)
        local id = predicate[2]
        local node = match[id] and match[id][1]
        if not node then
            return
        end

        local capture_metadata = metadata[id] or {}
        local text = vim.treesitter.get_node_text(node, source, { metadata = capture_metadata }) or ''
        capture_metadata.text = text:lower()
        metadata[id] = capture_metadata
    end, { force = true })
end

return M
