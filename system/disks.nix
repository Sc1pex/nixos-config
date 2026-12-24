# Where NixOS lives on the laptop, and how it boots.
{
  fileSystems = {
    # One btrfs filesystem across both SSDs
    "/" = {
      device = "/dev/disk/by-uuid/e6fd86d2-61b6-45d0-ba85-b470186838db";
      fsType = "btrfs";
      options = [ "subvol=nixos" "compress=zstd:1" "noatime" ];
    };
    # Windows boots from this partition too, so it must never be formatted.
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
    };
  };

  services.btrfs.autoScrub.enable = true;
}
