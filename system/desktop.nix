{ config, inputs, lib, pkgs, ... }:
let
  # Used by the capture panel in Dux
  dux-capture = pkgs.writeShellApplication {
    name = "dux-capture";
    runtimeInputs = with pkgs; [
      coreutils
      ffmpeg
      glib
      grim
      jq
      libnotify
      pulseaudio # pactl
      util-linux
      wl-clipboard
      xdg-user-dirs
      xdg-utils
      # can also leave out the mouse pointer
      (wf-recorder.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace src/main.cpp --replace-fail "screencopy_manager, 1," 'screencopy_manager, getenv("WF_RECORDER_HIDE_POINTER") ? 0 : 1,'
        '';
      }))
    ];
    text = builtins.readFile ../files/dux-capture.sh;
  };
in
{
  imports = [ inputs.dux.nixosModules.default ];

  # Hyprland is the main session. GNOME stays as a second choice on the login screen.
  programs.hyprland = {
    enable = true;
    withUWSM = true;
  };
  services = {
    displayManager = {
      gdm.enable = true;
      defaultSession = "hyprland-uwsm";
    };
    desktopManager.gnome = {
      enable = true;
      # Makes older GTK apps look like the newer ones
      extraGSettingsOverrides = ''
        [org.gnome.desktop.interface]
        gtk-theme='adw-gtk3-dark'
      '';
    };
  };

  programs.dank-material-shell = {
    enable = true;
    systemd.enable = true;
    # Built with the libraries its developers use. By default it would be built with this system's.
    package = inputs.dux.packages.${pkgs.stdenv.hostPlatform.system}.dms-shell;
    plugins = {
      dankKDEConnect.src = "${inputs.dux-plugins}/DankKDEConnect";
      powerLimit.src = ../plugins/powerLimit;
      hdr.src = ../plugins/hdr;
    };
  };
  # Only in Hyprland, or it would also start inside GNOME
  systemd.user.services.dms.unitConfig.ConditionEnvironment = "XDG_CURRENT_DESKTOP=Hyprland";

  fonts.packages = with pkgs; [
    nerd-fonts.geist-mono
    geist-font
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
  ];

  environment.systemPackages = with pkgs; [
    dux-capture
    adw-gtk3
    wl-clipboard
    brightnessctl
    playerctl
    xrdb
    sushi
    # for the GNOME session
    gnomeExtensions.appindicator
    gnomeExtensions.clipboard-indicator
    gnomeExtensions.just-perfection
    gnomeExtensions.tailscale-status
  ];

  # Its Energy Saver limits videos to 30 frames per second
  programs.chromium = {
    enable = true;
    extraOpts.BatterySaverModeAvailability = 0;
  };

  # Electron and Chromium apps use Wayland directly
  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    XCURSOR_THEME = "Adwaita";
    XCURSOR_SIZE = "24";
  };

  # Password rules for Dux's lock screen. Without this, Dux writes its own copy into the home folder,
  # with paths that a later cleanup of old packages could remove.
  security.pam.services.dankshell = {
    enableGnomeKeyring = true;
    howdy.enable = true;
  };
  security.pam.services.sudo.howdy.enable = true;
  security.pam.howdy.enable = false;
  services.howdy = {
    enable = true;
    control = "sufficient";
    package = pkgs.howdy.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [
        ../patches/howdy-ir-light.patch
        ../patches/howdy-close-window.patch
      ];
    });
  };

  # Dux may set Chromium's theme colour, and only that, without asking for a password
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (action.id == "org.freedesktop.policykit.exec" &&
          String(action.lookup("program")).indexOf("${config.programs.dank-material-shell.package}/bin/") == 0 &&
          / browser-policy (clear|set [0-9a-f]{6} [a-z,]+)$/.test(action.lookup("command_line")) &&
          subject.local && subject.active && subject.isInGroup("wheel"))
        return polkit.Result.YES;
    });
  '';
}
