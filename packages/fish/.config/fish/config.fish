# =============================================================================
# FISH CONFIGURATION
# =============================================================================

# =============================================================================
# ENVIRONMENT VARIABLES & PATHS (OS Specific)
# =============================================================================

set -l os (uname -s)

if test "$os" = "Darwin"
    # macOS specific
    fish_add_path --global \
        /opt/homebrew/bin \
        /opt/homebrew/sbin \
        $HOME/.local/bin \
        $HOME/.cargo/bin \
        $HOME/go/bin \
        $HOME/.composer/vendor/bin \
        $HOME/Library/pnpm
else if test "$os" = "Linux"
    # Linux specific
    if test -d /home/linuxbrew/.linuxbrew/bin
        fish_add_path --global /home/linuxbrew/.linuxbrew/bin
    end
    fish_add_path --global $HOME/.local/bin
    fish_add_path --global $HOME/.cargo/bin
    fish_add_path --global $HOME/go/bin
end

# Per-host paths and environment values belong in this untracked file. Start
# with local.fish.example, which is installed beside this configuration.
if test -r "$__fish_config_dir/local.fish"
    source "$__fish_config_dir/local.fish"
end

# Set default editor
set -gx EDITOR nvim

# FZF configuration
set -gx FZF_DEFAULT_COMMAND 'fd --type file --follow'
set -gx FZF_CTRL_T_COMMAND 'fd --type file --follow'
set -gx FZF_DEFAULT_OPTS '--height 20%'

# Colored man output
set -gx LESS_TERMCAP_mb \e'[01;31m'       # begin blinking
set -gx LESS_TERMCAP_md \e'[01;38;5;74m'  # begin bold
set -gx LESS_TERMCAP_me \e'[0m'           # end mode
set -gx LESS_TERMCAP_se \e'[0m'           # end standout-mode
set -gx LESS_TERMCAP_so \e'[38;5;246m'    # begin standout-mode - info box
set -gx LESS_TERMCAP_ue \e'[0m'           # end underline
set -gx LESS_TERMCAP_us \e'[04;38;5;146m' # begin underline

# Claude w/ DeepSeek
set -x ANTHROPIC_BASE_URL https://api.deepseek.com/anthropic
set -x ANTHROPIC_MODEL deepseek-v4-pro[1m]
set -x ANTHROPIC_DEFAULT_OPUS_MODEL deepseek-v4-pro[1m]
set -x ANTHROPIC_DEFAULT_SONNET_MODEL deepseek-v4-pro[1m]
set -x ANTHROPIC_DEFAULT_HAIKU_MODEL deepseek-v4-flash
set -x CLAUDE_CODE_SUBAGENT_MODEL deepseek-v4-flash
set -x CLAUDE_CODE_EFFORT_LEVEL max

# Optional per-host mappings contain store references, never secret values.
if test -r "$__fish_config_dir/secrets.local.fish"
    source "$__fish_config_dir/secrets.local.fish"
end
# Missing or locked stores are allowed; an inherited token is preserved.
dotfiles_load_secret ANTHROPIC_AUTH_TOKEN keychain codex-deepseek-anthropic-token; or true

# Keep environment variables available to scripts, and skip the interactive UI.
status is-interactive; or return

if string match -qr '^(xterm-kitty|alacritty|xterm-ghostty)$' -- "$TERM"
    if not set -q TMUX; and command -q tmux
        exec tmux
    end
end

# =============================================================================
# ABBREVIATIONS
# =============================================================================

# System shortcuts
abbr -a yr 'cal -y'
abbr -a e nvim
abbr -a vi nvim
abbr -a vimdiff 'nvim -d'

# Development shortcuts
abbr -a c cargo
abbr -a ct 'cargo t'
abbr -a m make

# My own shortcuts
abbr -a an antigravity
abbr -a lg lazygit

# Git shortcuts
abbr -a g git
abbr -a gc 'git checkout'
abbr -a ga 'git add -p'
abbr -a gah 'git pull --rebase --autostash'
abbr -a pr 'gh pr create -t (git show -s --format=%s HEAD) -b (git show -s --format=%B HEAD | tail -n+3)'

# AWS shortcuts
abbr -a amz 'env AWS_SECRET_ACCESS_KEY=(pass www/aws-secret-key | head -n1)'
abbr -a ais "aws ec2 describe-instances | jq '.Reservations[] | .Instances[] | {iid: .InstanceId, type: .InstanceType, key:.KeyName, state:.State.Name, host:.PublicDnsName}'"

# Keybase shortcuts
abbr -a ks 'keybase chat send'
abbr -a kr 'keybase chat read'
abbr -a kl 'keybase chat list'

# =============================================================================
# DYNAMIC ABBREVIATIONS (conditional on available tools)
# =============================================================================

# Better ls with eza if available
if command -q eza
    abbr -a l 'eza'
    abbr -a ls 'eza'
    abbr -a ll 'eza -l'
    abbr -a lll 'eza -la'
else
    abbr -a l 'ls'
    abbr -a ll 'ls -l'
    abbr -a lll 'ls -la'
end

# =============================================================================
# DIRECTORY NAVIGATION
# =============================================================================

if command -q zoxide
    zoxide init fish | source
else if test -f /usr/share/autojump/autojump.fish
    source /usr/share/autojump/autojump.fish
end

# =============================================================================
# FISH PROMPT CONFIGURATION
# =============================================================================

# Git prompt settings
set -g __fish_git_prompt_showuntrackedfiles 'yes'
set -g __fish_git_prompt_showdirtystate 'yes'
set -g __fish_git_prompt_showstashstate ''
set -g __fish_git_prompt_showupstream 'none'
set -g fish_prompt_pwd_dir_length 3

# =============================================================================
# CUSTOM FUNCTIONS
# =============================================================================

# Navigate to git repository root
function d --description "Navigate to git repository root"
    while test $PWD != "/"
        if test -d .git
            break
        end
        cd ..
    end
end

# Executes a command after a countdown
function countdown --description "Run a command after a countdown"
    argparse --name countdown h/help -- $argv
    if set -q _flag_h
        printf "Usage: countdown <seconds> <command...>\n"
        return 0
    end

    if test (count $argv) -lt 2
        printf "Usage: countdown <seconds> <command...>\n" >&2
        return 1
    end

    set -l seconds $argv[1]
    set -l cmd_to_run $argv[2..-1]

    if not string match -r '^[0-9]+$' -- "$seconds"
        echo "Error: <seconds> must be an integer." >&2
        return 1
    end

    tput sc # Save cursor
    for i in (seq $seconds -1 1)
        tput rc # Restore cursor
        tput el # Clear to end of line
        printf "Running '%s' in %ss..." "$cmd_to_run" $i
        sleep 1
    end

    tput rc # Restore cursor
    tput el # Clear to end of line
    eval $cmd_to_run
end

# 1Password CLI helper
function pwl --description "Sign in to 1Password"
    set -gx OP_SESSION_my (pw signin my --raw)
end

# SSH wrapper for specific hosts
function ssh --description "SSH wrapper with terminal fixes"
    switch $argv[1]
        case "*.amazonaws.com"
            env TERM=xterm /usr/bin/ssh $argv
        case "ubuntu@*"
            env TERM=xterm /usr/bin/ssh $argv
        case "*"
            /usr/bin/ssh $argv
    end
end

# Password manager integrations
function apass --description "Send password to Android device"
    if test (count $argv) -ne 1
        pass $argv
        return
    end
    asend (pass $argv[1] | head -n1)
end

function qrpass --description "Show password as QR code"
    if test (count $argv) -ne 1
        pass $argv
        return
    end
    qrsend (pass $argv[1] | head -n1)
end

function asend --description "Send text to Android device via ADB"
    if test (count $argv) -ne 1
        echo "No argument given"
        return
    end
    adb shell input text (echo $argv[1] | sed -e 's/ /%s/g' -e 's/\([#[()<>{}$|;&*\\~"\'`]\)/\\\\\1/g')
end

function qrsend --description "Display text as QR code"
    if test (count $argv) -ne 1
        echo "No argument given"
        return
    end
    qrencode -o - $argv[1] | feh --geometry 500x500 --auto-zoom -
end

# System resource limiting
function limit --description "Limit process to specific CPU cores"
    numactl -C 0,1,2 $argv
end

# Terminal info for remote systems
function remote_alacritty --description "Set up alacritty terminfo on remote system"
    # https://gist.github.com/costis/5135502
    set fn (mktemp)
    infocmp alacritty > $fn
    scp $fn $argv[1]":alacritty.ti"
    ssh $argv[1] tic "alacritty.ti"
    ssh $argv[1] rm "alacritty.ti"
end
