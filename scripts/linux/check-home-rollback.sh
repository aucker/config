#!/usr/bin/env bash
# Exercise the amadeus Home Manager profile without editing the checkout.
set -euo pipefail
cd "$(dirname "$0")/../.."
profile="$HOME/.local/state/nix/profiles/home-manager"
bin="$HOME/.nix-profile/bin"
old=$(readlink -e "$profile")
tools=(fish fzf fd bat rg zoxide eza starship btop fastfetch jq lazygit nvim tmux)
tmp=$(mktemp -d)
restore=0

finish() {
    local rc=$?
    trap - EXIT
    trap '' INT TERM HUP
    if (( restore )); then
        echo "Restoring $old"
        if ! "$old/activate" || ! baseline; then
            echo "Restore failed. Keep $tmp and run $old/activate" >&2
            exit 1
        fi
    fi
    rm -rf -- "$tmp"
    if (( rc == 0 )); then echo "Rollback verified. All 14 tools restored."; fi
    exit "$rc"
}

check_tools() {
    local tool
    for tool in "${tools[@]}"; do
        [[ -x "$bin/$tool" && "$bin/$tool" -ef "$old/home-path/bin/$tool" ]] || {
            echo "Unexpected executable: $tool" >&2
            return 1
        }
    done
}

baseline() {
    [[ "$profile" -ef "$old" && ! -e "$bin/hello" ]] && check_tools
}

trap finish EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

echo "Starting from $old at Git revision $(git rev-parse --short HEAD)"
baseline || { echo "Expected the full profile without hello." >&2; exit 1; }
cp -R nix "$tmp/source"
build() {
    nix build --no-update-lock-file --out-link "$tmp/$1" \
        "path:$tmp/source#homeConfigurations.\"aucker@amadeus\".activationPackage"
}
build baseline
[[ "$tmp/baseline" -ef "$old" ]] || {
    echo "Repository and active generation differ. Nothing activated." >&2
    exit 1
}
sed -i '/home.packages = with pkgs; \[/a\    hello' "$tmp/source/packages.nix"
build trial
[[ -x "$tmp/trial/home-path/bin/hello" ]] || exit 1
baseline
echo "Temporary generation: $(readlink -e "$tmp/trial")"
echo "Manual recovery if disconnected: $old/activate"
restore=1
"$tmp/trial/activate"
[[ "$profile" -ef "$tmp/trial" && "$bin/hello" -ef "$tmp/trial/home-path/bin/hello" ]]
check_tools
LC_ALL=C "$bin/hello"
# The EXIT trap restores the captured store path, including on test failure.
