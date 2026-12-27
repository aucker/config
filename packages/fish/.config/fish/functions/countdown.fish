function countdown --description "Run a command after a countdown"
    argparse --stop-nonopt --name countdown h/help -- $argv
    or return 2
    if set -q _flag_h
        echo 'Usage: countdown <seconds> <command...>'
        return 0
    end
    if test (count $argv) -lt 2; or not string match -qr '^[0-9]+$' -- "$argv[1]"
        echo 'Usage: countdown <seconds> <command...>' >&2
        return 1
    end

    set -l seconds $argv[1]
    set -e argv[1]
    while test "$seconds" -gt 0
        printf '\rRunning %s in %ss... ' "$argv[1]" "$seconds"
        sleep 1; or return 1
        set seconds (math "$seconds - 1")
    end
    if test -t 1
        printf '\r\e[K'
    end
    $argv
end
