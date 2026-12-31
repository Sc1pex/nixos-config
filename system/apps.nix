{ inputs, lib, pkgs, ... }:
let
  dux = name: inputs.${name}.packages.${pkgs.stdenv.hostPlatform.system}.default;

  # KDE apps are white outside KDE unless its theme part tells them otherwise. Only for the apps that need it,
  # because Dux is a Qt program too and must not load this. The colours are in ~/.config/kdeglobals.
  kdeLook = package: pkgs.symlinkJoin {
    name = "${package.name}-with-look";
    paths = [ package ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      for program in filelight kdeconnect-app kdeconnect-settings kdeconnect-sms kdeconnect-handler; do
        if [ -e $out/bin/$program ]; then
          wrapProgram $out/bin/$program --set QT_QPA_PLATFORMTHEME kde \
            --prefix QT_PLUGIN_PATH : ${pkgs.kdePackages.plasma-integration}/lib/qt-6/plugins:${pkgs.kdePackages.breeze}/lib/qt-6/plugins
        fi
      done
    '';
  };

  mesa-26-2 = pkgs.writeShellScriptBin "mesa-26-2" ''
    export VK_DRIVER_FILES=${inputs.nixpkgs-mesa-26-2.legacyPackages.x86_64-linux.mesa}/share/vulkan/icd.d/intel_icd.x86_64.json
    exec "$@"
  '';
in
{
  programs = {
    steam = {
      enable = true;
      extraPackages = [ mesa-26-2 ];
      package = pkgs.steam.override {
        extraEnv = {
          PROTON_ENABLE_WAYLAND = "1";
          PROTON_ENABLE_HDR = "1";
        };
      };
    };
    gamemode.enable = true;
    kdeconnect = {
      enable = true;
      package = kdeLook pkgs.kdePackages.kdeconnect-kde;
    };
    wireshark = {
      enable = true;
      package = pkgs.wireshark;
    };
  };

  environment.systemPackages = with pkgs; [
    pulseaudio # for pactl

    openmw

    chromium
    vlc
    mangohud
    (kdeLook kdePackages.filelight)
    (dux "dux-files")
    (dux "dux-calendar")
    (dux "dux-edit")
    (dux "dux-search")
    transmission_4-gtk
    mission-center
    # Without a default, email links would open whichever browser is found first
    (makeDesktopItem {
      name = "no-email";
      desktopName = "No email app";
      exec = "${coreutils}/bin/true";
      noDisplay = true;
      mimeTypes = [ "x-scheme-handler/mailto" ];
    })
    (blender.override { oneapiSupport = true; })
  ];

  environment.pathsToLink = [ "/share/polkit-1" ]; # lets Dux Files and Edit ask for the admin password
  # What opens what. To go back to GNOME's: org.gnome.Nautilus, org.gnome.TextEditor, org.gnome.Calendar
  # here, and Super+E in home/hypr/hyprland.lua.
  xdg.mime.defaultApplications =
    let
      opens = app: types: lib.genAttrs types (_: "${app}.desktop");
    in
    opens "dev.duxlabs.files" [
      "inode/directory"
      "x-scheme-handler/trash"
      "x-scheme-handler/sftp"
      "x-scheme-handler/smb"
      "application/zip"
      "application/x-tar"
      "application/gzip"
      "application/x-compressed-tar"
      "application/x-bzip2-compressed-tar"
      "application/x-xz-compressed-tar"
      "application/x-zstd-compressed-tar"
      "application/x-7z-compressed"
      "application/vnd.rar"
    ]
    // opens "dev.duxlabs.edit" [
      "text/plain"
      "text/markdown"
      "application/x-zerosize"
      "text/x-log"
      "text/csv"
      "text/x-patch"
      "application/json"
      "application/xml"
      "application/yaml"
      "application/toml"
      "application/x-shellscript"
      "text/x-python"
      "text/x-csrc"
      "text/x-chdr"
      "text/x-c++src"
      "text/x-c++hdr"
      "text/rust"
      "text/javascript"
      "text/css"
      "text/x-nix"
    ]
    // opens "chromium-browser" [
      "x-scheme-handler/chrome"
      "x-scheme-handler/http"
      "x-scheme-handler/https"
      "text/html"
      "text/xml"
      "application/xhtml+xml"
      "application/rss+xml"
      "application/rdf+xml"
      "application/pdf"
      "video/ogg"
      "video/webm"
    ]
    // opens "org.gnome.Loupe" [
      "image/png"
      "image/jpeg"
      "image/gif"
      "image/webp"
      "image/avif"
      "image/svg+xml"
      "image/bmp"
      "image/tiff"
    ]
    // opens "vlc" [
      "audio/flac"
      "audio/x-flac"
      "audio/ogg"
      "audio/x-vorbis+ogg"
      "audio/opus"
      "audio/x-opus+ogg"
      "audio/mpeg"
      "audio/mp4"
      "audio/aac"
      "audio/wav"
      "audio/x-wav"
      "audio/vnd.wave"
      "audio/webm"
    ]
    // opens "no-email" [ "x-scheme-handler/mailto" ]
    // opens "dev.duxlabs.calendar" [
      "text/calendar"
      "x-scheme-handler/webcal"
      "x-scheme-handler/webcals"
    ];
  xdg.mime.removedAssociations."x-scheme-handler/mailto" = "app.zen_browser.zen.desktop";

  # Its windows for opening and saving files, in apps that ask the system for one. To go back, remove this
  # and the two lines in home/default.nix under uwsm/env-hyprland.
  xdg.portal = {
    extraPortals = [ (dux "dux-files") ];
    config.hyprland = {
      default = [ "hyprland" "gtk" ];
      "org.freedesktop.impl.portal.FileChooser" = [ "dfiles" "gtk" ];
    };
  };

  # Keeps Dux Files ready in the background, so it opens at once and answers "show in folder" from other apps
  systemd.packages = [ (dux "dux-files") ];
  systemd.user.services.dfiles = {
    wantedBy = [ "graphical-session.target" ];
    unitConfig.ConditionEnvironment = "XDG_CURRENT_DESKTOP=Hyprland"; # GNOME keeps its own
    # At the first login Dux hasn't written its colours yet, and Files doesn't notice when they appear later
    after = [ "dms.service" ];
    serviceConfig.ExecStartPre = "-${pkgs.writeShellScript "wait-for-dux-colours" ''
      for _ in $(${pkgs.coreutils}/bin/seq 75); do
        [ -s "''${XDG_CACHE_HOME:-$HOME/.cache}/dms/dms-colors.json" ] && exit
        ${pkgs.coreutils}/bin/sleep 0.2
      done
    ''}";
  };

  # Index of file names and contents, for the search in Dux Files. Only reachable by your own programs.
  systemd.user.services.dsearch = {
    description = "File search for Dux";
    wantedBy = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart = "${lib.getExe (dux "dux-search")} serve";
      Restart = "on-failure";
      Nice = 19;
      IOSchedulingClass = "idle";
    };
  };

  services.flatpak = {
    enable = true;
    packages = [
      "app.zen_browser.zen"
      "net.audiorelay.AudioRelay"
      "com.stremio.Stremio"
      "org.gnome.NetworkDisplays"
      "com.github.tchx84.Flatseal"
      "com.discordapp.Discord"
      "com.heroicgameslauncher.hgl"
      "com.usebottles.bottles"
      "com.vysp3r.ProtonPlus"
      "be.alexandervanhee.gradia"
      "com.github.PintaProject.Pinta"
      "org.kicad.KiCad"
      "org.libreoffice.LibreOffice"
      "io.gitlab.adhami3310.Impression"
    ];
    overrides.settings."com.heroicgameslauncher.hgl".Context.filesystems = [ "~/Games" ];
    update.auto = {
      enable = true;
      onCalendar = "weekly";
    };
  };
  # Install them in the background: Hyprland waits for startup to finish, and this would hold up login
  systemd.services.flatpak-managed-install.serviceConfig.Type = lib.mkForce "exec";

  networking.firewall.allowedUDPPorts = [ 59100 ]; # sound from AudioRelay
}
