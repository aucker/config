function pwl --description "Sign in to 1Password"
    set -gx OP_SESSION_my (pw signin my --raw)
end
