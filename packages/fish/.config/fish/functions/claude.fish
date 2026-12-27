function claude --description 'Run Claude with the configured provider'
    if test -n "$ANTHROPIC_AUTH_TOKEN"; or not command -q security
        command claude $argv
        return $status
    end

    # Isolate the helper's global export, even when Claude is interrupted.
    set -l helper (path dirname (path resolve (status filename)))/dotfiles_load_secret.fish
    set -l shell (status fish-path)
    $shell --no-config -c '
        source "$argv[1]"
        dotfiles_load_secret ANTHROPIC_AUTH_TOKEN keychain codex-deepseek-anthropic-token; or true
        exec claude $argv[2..]
    ' "$helper" $argv
end
