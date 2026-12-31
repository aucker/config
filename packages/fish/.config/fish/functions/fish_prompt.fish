function fish_prompt --description 'Write out the prompt'
    set -l last_status $status
    set -l duration $CMD_DURATION
    set_color brblack
    printf '[%s] ' (date "+%H:%M")

    if fish_is_root_user
        set_color --bold red
        printf 'root@%s ' (prompt_hostname)
    else if set -q SSH_CONNECTION; or set -q SSH_TTY
        set_color --bold brmagenta
        printf '@%s ' (prompt_hostname)
    end
    set_color normal

    set_color yellow
    if test "$PWD" = "$HOME"
        printf '~'
    else
        printf '%s' (path basename -- "$PWD")
    end
    set_color green
    printf '%s ' (fish_git_prompt)
    if test "$last_status" -ne 0
        set_color red
        printf '✗ %d ' $last_status
    end
    if test -n "$duration"; and test "$duration" -ge 2000
        set_color brblack
        printf '%.1fs ' (math "$duration / 1000")
    end
    set_color red
    echo -n '| '
    set_color normal
end
