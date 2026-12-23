{ inputs, ... }:
{
  imports = [
    inputs.home-manager.nixosModules.home-manager
    inputs.nix-flatpak.nixosModules.nix-flatpak
    ./hardware.nix
    ./disks.nix
    ./power.nix
    ./base.nix
    ./desktop.nix
    ./face-login.nix
    ./apps.nix
    ./dev.nix
    ./themes.nix
  ];

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    # If one of our files is already there, it is renamed. Otherwise the whole home folder would stay unconfigured.
    backupFileExtension = "before-nix";
    users.scipex = ../home;
  };

  # The release this was first installed with. Leave it alone when upgrading.
  system.stateVersion = "26.11";
}
