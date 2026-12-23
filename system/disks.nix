# Where NixOS lives on the laptop, and how it boots.
let
  # One btrfs filesystem across both SSDs, shared with Bluefin. NixOS only uses its own subvolume, nixos.
  subvol = name: {
    device = "/dev/disk/by-uuid/e6fd86d2-61b6-45d0-ba85-b470186838db";
    fsType = "btrfs";
    options = [ "subvol=${name}" "compress=zstd:1" "noatime" ];
  };
in
{
  fileSystems = {
    "/" = subvol "nixos";
    # Your Bluefin home, to look things up or copy them. Read-only, so nothing in it can change from here.
    # Not directly under /, because distrobox fails on a read-only folder there.
    "/mnt/bluefin" = subvol "home" // {
      options = [ "subvol=home" "ro" "nofail" "noatime" ];
    };
    # The existing EFI partition. Windows and Bluefin boot from it too, so it must never be formatted.
    "/boot" = {
      device = "/dev/disk/by-uuid/70EE-A45C";
      fsType = "vfat";
      options = [ "umask=0077" ];
    };
  };

  boot.loader = {
    timeout = 5;
    efi.canTouchEfiVariables = true;
    systemd-boot = {
      enable = true;
      configurationLimit = 5; # the EFI partition is only 600 MB
      extraEntries."bluefin.conf" = ''
        title Bluefin
        efi /EFI/fedora/shim.efi
        sort-key o_bluefin
      '';
    };
  };

  services.btrfs.autoScrub.enable = true;
}
