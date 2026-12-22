{
  description = "Home Manager for aucker on amadeus";

  inputs = {
    nixpkgs.url = "https://mirrors.ustc.edu.cn/nix-channels/nixpkgs-unstable/nixexprs.tar.xz";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, home-manager, ... }: let
    host = import ./hosts/amadeus.nix;
  in {
    homeConfigurations."aucker@amadeus" = home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.${host.system};
      extraSpecialArgs = { inherit host; };
      modules = [ ./home.nix ];
    };
  };
}
