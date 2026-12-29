{ lib, pkgs, ... }:
{
  networking = {
    hostName = "mainframe";
    networkmanager.enable = true;
  };

  time.timeZone = "Europe/Bucharest";
  i18n.defaultLocale = "en_US.UTF-8";
  console.keyMap = "us";
  services.xserver.xkb = {
    layout = "us,ro";
    variant = ",std";
  };

  users.users.scipex = {
    isNormalUser = true;
    extraGroups = [ "wheel" "networkmanager" "dialout" "docker" "libvirtd" "wireshark" ];
  };

  services = {
    tailscale = {
      enable = true;
      extraSetFlags = [ "--operator=scipex" ];
    };
    resolved = {
      enable = true;
      settings.Resolve.MulticastDNS = false; # avahi does that
    };
    printing.enable = true;
    avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
    };
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };
  };
  security.rtkit.enable = true;

  environment.etc.nixos.source = "/home/scipex/nixos-config";

  nix = {
    settings = {
      experimental-features = [ "nix-command" "flakes" ];
      auto-optimise-store = true;
      substituters = [ "https://nix-cache.duxlabs.dev" ];
      trusted-public-keys = [ "dux-1:lrBykuzHKu9F6WsCbK83C9/uOrfqUY1kflRZtrUcMF0=" ];
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
  };
  nixpkgs.config.allowUnfree = true;

  # Lets programs built for other distributions start
  programs.nix-ld.enable = true;

  # Otherwise the next login waits up to 90 seconds for a program that does not quit
  systemd.user.settings.Manager.DefaultTimeoutStopSec = "10s";
}
