function d --description "Navigate to git repository root"
    set -l root (command git rev-parse --show-toplevel)
    or return 1
    cd -- "$root"
end
