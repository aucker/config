function fish_user_key_bindings
    # Older fzf releases lack --fish. Leave Fish's history binding intact then.
    if command -q fzf
        fzf --fish 2>/dev/null | source
    end
    bind \cz 'fg &>/dev/null'
end
