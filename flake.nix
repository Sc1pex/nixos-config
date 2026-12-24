{
  description = "Laptop";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-flatpak.url = "github:gmodena/nix-flatpak/v0.8.0";

    # Mesa 26.2.6: LEGO Batman hangs the graphics chip with 26.3
    nixpkgs-mesa-26-2.url = "github:NixOS/nixpkgs/305c808dca6504500250e42a28e2c74f4d6d9f75";

    # My fork: Dux 2.2.1 with my own changes, on the branch "laptop"
    dux.url = "github:Sc1pex/dux-shell/v2.2.1-custom.5";
    dux-files.url = "github:duxlabs-dev/dux-files/v2.2.1";
    dux-calendar.url = "github:duxlabs-dev/dux-calendar/v2.2.1";
    dux-edit.url = "github:duxlabs-dev/dux-edit/v2.2.1";
    dux-search.url = "github:duxlabs-dev/dux-search/v2.2.1";
    dux-plugins = {
      # Has no version tags, so a commit. Change it together with the Dux version above.
      url = "github:duxlabs-dev/dux-plugins/31a85c965a161059fa56ab22050a1ce4d9480100";
      flake = false;
    };
  };

  outputs =
    { nixpkgs, ... }@inputs:
    {
      nixosConfigurations.mainframe = nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs; };
        modules = [ ./system ];
      };
    };
}
