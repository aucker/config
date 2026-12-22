{ host, ... }:
{
  imports = [ ./packages.nix ];
  home = {
    inherit (host) username homeDirectory stateVersion;
  };
  programs.home-manager.enable = true;
}
