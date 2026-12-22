#!/usr/bin/env bash
# Preview a nixpkgs refresh for amadeus. Never activate or edit the checkout.
set -euo pipefail
cd "$(dirname "$0")/../.."
old=$(readlink -e "$HOME/.local/state/nix/profiles/home-manager")
target='homeConfigurations."aucker@amadeus".activationPackage'

compare() {
    local new=$1 tool before after
    printf '%-12s %-27s %s\n' Tool Current Candidate
    for tool in fish fzf fd bat rg zoxide eza starship btop fastfetch jq lazygit nvim tmux; do
        before=$(readlink -e "$old/home-path/bin/$tool")
        after=$(readlink -e "$new/home-path/bin/$tool")
        [[ -x "$after" ]] || return 1
        before=${before#/nix/store/}
        after=${after#/nix/store/}
        before=${before%%/*}
        after=${after%%/*}
        printf '%-12s %-27s %s\n' "$tool" "${before#*-}" "${after#*-}"
    done
    nix path-info -Sh "$old" "$new"
    nix store diff-closures "$old" "$new"
}

if [[ ${1:-} == --compare ]]; then
    compare "$(readlink -e "${2:?provide a generation path}")"
    exit
fi
[[ $# == 0 ]] || exit 2
if [[ -n $(git status --porcelain -- nix/) ]]; then
    echo "Review uncommitted nix/ changes before previewing an update." >&2
    exit 1
fi
nix store info
root="$HOME/.local/state/nix-update"
mkdir -p "$root"
work=$(mktemp -d "$root/preview.XXXXXXXX")
echo "Preview directory: $work"
git rev-parse HEAD > "$work/revision"
printf '%s\n' "$old" > "$work/original"
cp -R nix "$work/source"
cd "$work/source"
flake="path:$PWD"
echo "Checking the locked configuration"
baseline=$(nix build --no-update-lock-file --no-link --print-out-paths "$flake#$target")
[[ "$baseline" == "$old" ]] || { echo "Active profile differs from the locked build." >&2; exit 1; }
cp flake.lock ../original.lock
SECONDS=0
nix flake update --refresh nixpkgs --flake "$flake"
if cmp -s ../original.lock flake.lock; then
    echo "No lock change. No update to count."
    exit 0
fi
diff -u ../original.lock flake.lock || [[ $? == 1 ]]
if ! jq -e --slurp '(.[0] | del(.nodes.nixpkgs.locked)) == (.[1] | del(.nodes.nixpkgs.locked))' ../original.lock flake.lock >/dev/null; then
    echo "Unexpected input change. Review the lock diff." >&2
    exit 1
fi
nix build --no-update-lock-file --out-link ../candidate "$flake#$target"
echo "Refresh and build took ${SECONDS}s" | tee ../duration.txt
compare "$(readlink -e ../candidate)" | tee ../comparison.txt
df -h /nix/store
echo "Preview only. Live profile and repository lock file unchanged."
