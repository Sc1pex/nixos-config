# Lenovo IdeaPad Pro 5 16IPH11: Panther Lake, Arc B390
{ lib, pkgs, modulesPath, ... }:
{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  zramSwap.enable = true;

  boot = {
    kernelPackages = pkgs.linuxPackages_latest;
    kernelModules = [ "kvm-intel" ];
    initrd.availableKernelModules = [ "nvme" "xhci_pci" "thunderbolt" "usb_storage" "sd_mod" ];
  };

  hardware = {
    enableRedistributableFirmware = true;
    cpu.intel.updateMicrocode = true;
    bluetooth.enable = true;
    i2c.enable = true; # brightness of external monitors
    graphics = {
      enable = true;
      enable32Bit = true;
      extraPackages = with pkgs; [ intel-media-driver vpl-gpu-rt intel-compute-runtime ];
    };
  };

  # Without this the touchpad can get stuck treating the first finger as a palm: one finger does nothing,
  # two act as one. Swapped into the finished system, so nothing else has to be rebuilt.
  # Fixed in libinput 1.32, so it drops out by itself once NixOS has that.
  # Side effect: "nix flake check" fails, and a dry run really builds, because the finished system has to exist first.
  system.replaceDependencies.replacements = lib.optional (lib.versionOlder pkgs.libinput.version "1.31.901") {
    oldDependency = pkgs.libinput.out;
    newDependency =
      (pkgs.libinput.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ../patches/libinput-palm-state.patch ];
      })).out;
  };

  services = {
    fwupd.enable = true;
    # The Keychron receiver often fails to restore after sleep, which freezes the wakeup for 5 seconds
    udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="3434", ATTR{idProduct}=="d028", ATTR{power/persist}="0"
    '';
    udev.packages = [
      (pkgs.runCommand "xilinx-digilent-udev-rules" { } ''
        install -Dm644 ${../files/52-xilinx-digilent-usb.rules} $out/lib/udev/rules.d/52-xilinx-digilent-usb.rules
      '')
    ];
  };

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
