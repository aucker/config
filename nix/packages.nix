{ pkgs, ... }:
{
  home.packages = with pkgs; [
    # Shell and navigation
    fish
    fzf
    starship
    zoxide

    # Files and search
    bat
    eza
    fd
    ripgrep

    # Development
    jq
    lazygit
    neovim
    tmux

    # System information
    btop
    fastfetch
  ];
}
