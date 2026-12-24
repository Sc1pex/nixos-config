# Your home folder. There are two kinds of files:
#   core    only you write them. They come from here, are read-only, and change with a rebuild.
#   seeded  a program writes them too (menus, the theme). They are copied once, and are the program's after that.
{ config, lib, pkgs, ... }:
let
  # The theme on first start. Afterwards change it in Dux: Settings > Appearance.
  # Accents: rosewater flamingo pink mauve red maroon peach yellow green teal sky sapphire blue lavender
  flavor = "mocha";
  accent = "mauve";

  themeFile = "${config.xdg.configHome}/dms/themes/catppuccin/theme.json";
  themes = pkgs.runCommand "dux-themes" { } ''
    ${lib.getExe pkgs.python3Minimal} ${../themes/make-previews.py} ${../themes/dux} $out
  '';
  duxSettings = pkgs.writeText "dux-settings.json" (
    builtins.toJSON (
      lib.importJSON ./dux/settings.json
      // {
        customThemeFile = themeFile;
        registryThemeVariants.catppuccin = {
          dark = { inherit flavor accent; };
          light = {
            flavor = "latte";
            inherit accent;
          };
        };
      }
    )
  );
in
{
  imports = [
    ./neovim.nix
    ./shell.nix
  ];

  home.stateVersion = "26.11";

  xdg.configFile = {
    "hypr/hyprland.lua".source = ./hypr/hyprland.lua;
    "hypr/screens.lua".source = ./hypr/screens.lua;
    "hypr/shared_workspaces.lua".source = ./hypr/shared_workspaces.lua;
    "hypr/stacking.lua".source = ./hypr/stacking.lua;
    "hypr/window_switcher.lua".source = ./hypr/window_switcher.lua;
    # GNOME apps ask the system for file windows, instead of showing their own
    "uwsm/env-hyprland".text = ''
      export GTK_USE_PORTAL=1
      export GDK_DEBUG=portals
      export _JAVA_AWT_WM_NONREPARENTING=1
    '';
    "rclone/rclone.conf".text = ''
      [ociarm]
      type = sftp
      ssh = ssh ociarm
      shell_type = unix
      md5sum_command = md5sum
      sha1sum_command = sha1sum
    '';
    # GNOME and KDE apps follow Dux too: it writes its colours to the files named here
    "gtk-4.0/gtk.css".text = ''
      @import url("dank-colors.css");
    '';
    "gtk-3.0/gtk.css".text = ''
      @import url("dank-colors.css");
    '';
    "kdeglobals" = {
      force = true;
      source = config.lib.file.mkOutOfStoreSymlink "${config.xdg.dataHome}/color-schemes/DankMatugen.colors";
    };
    # Shortcuts. The settings of both are seeded below, because their menus and the theme switch write to them.
    "Code/User/keybindings.json".source = ./vscode/keybindings.json;
    "zed/keymap.json".source = ./zed/keymap.json;
    "dms/themes" = {
      source = themes;
      recursive = true;
    };
  };

  xdg.desktopEntries."com.anthropic.Claude" = {
    name = "Claude";
    icon = "claude-desktop";
    exec = "distrobox-enter -n claude-desktop -- claude-desktop --password-store=gnome-libsecret %U";
    mimeType = [ "x-scheme-handler/claude" ];
    categories = [ "Utility" "Development" ];
    settings.StartupWMClass = "com.anthropic.Claude";
  };

  xdg.desktopEntries.vivado = {
    name = "Vivado";
    icon = "${config.home.homeDirectory}/distrobox-homes/vivado/Xilinx/2025.2/Vivado/doc/images/vivado_logo.png";
    exec = "distrobox-enter -n vivado --no-workdir -- env _JAVA_AWT_WM_NONREPARENTING=1 JAVA_TOOL_OPTIONS=-Dawt.useSystemAAFontSettings=on ${config.home.homeDirectory}/distrobox-homes/vivado/Xilinx/2025.2/Vivado/bin/vivado";
    categories = [ "Development" "Electronics" ];
    settings.StartupWMClass = "Vivado";
  };

  home.file."distrobox-homes/vivado/.local/share/fonts/geist".source = "${pkgs.geist-font}/share/fonts/opentype";

  # The seeded files
  home.activation.seed = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    seed() { [ -e "$2" ] || run install -Dm644 "$1" "$2"; }
    seed ${./vscode/settings.json} "${config.xdg.configHome}/Code/User/settings.json"
    seed ${./zed/settings.json} "${config.xdg.configHome}/zed/settings.json"
    seed ${duxSettings} "${config.xdg.configHome}/dms/settings.json"
    seed ${./dux/plugin_settings.json} "${config.xdg.configHome}/dms/plugin_settings.json"
    seed ${./dux/session.json} "${config.xdg.stateHome}/dms/session.json"
    # skip the welcome and "What's New" windows
    run touch "${config.xdg.configHome}/dms/.firstlaunch" "${config.xdg.configHome}/dms/.changelog-2.2"
    # hyprland.lua loads these, so they have to exist before Dux first writes them
    run mkdir -p "${config.xdg.configHome}/hypr/dms"
    run touch "${config.xdg.configHome}"/hypr/dms/{outputs,input,cursor}.lua
  '';

  # One shared folder for compiled Rust dependencies
  home.file.".cargo/config.toml".text = ''
    [build]
    build-dir = "{cargo-cache-home}/shared-build"
  '';

  systemd.user.timers.empty-trash = {
    Unit.Description = "Empty the trash daily";
    Timer = {
      OnCalendar = "daily";
      Persistent = true;
    };
    Install.WantedBy = [ "timers.target" ];
  };

  systemd.user.services = {
    empty-trash = {
      Unit.Description = "Delete what has been in the trash for over 30 days";
      Service = {
        Type = "oneshot";
        ExecStart = "${pkgs.trash-cli}/bin/trash-empty -f --trash-dir=%h/.local/share/Trash 30";
      };
    };
    cv-mount = {
      Unit = {
        Description = "Mount the jobhunter CV folder";
        After = [ "network-online.target" ];
      };
      Service = {
        Type = "notify";
        Environment = "PATH=/run/wrappers/bin:/run/current-system/sw/bin";
        ExecStartPre = "/run/current-system/sw/bin/mkdir -p %h/Documents/cv";
        ExecStart = "/run/current-system/sw/bin/rclone mount ociarm:jobhunter/cvs %h/Documents/cv --vfs-cache-mode full --vfs-cache-max-age 72h --dir-cache-time 10s --attr-timeout 5s --log-level NOTICE";
        ExecStop = "/run/wrappers/bin/fusermount3 -uz %h/Documents/cv";
        Restart = "on-failure";
        RestartSec = 5;
        RestartSteps = 6;
        RestartMaxDelaySec = 300;
      };
      Install.WantedBy = [ "default.target" ];
    };
    tcpuart = {
      Unit = {
        Description = "TCP UART bridge";
        ConditionPathExists = "%h/.cargo/bin/tcpuart-daemon";
      };
      Service = {
        ExecStart = "%h/.cargo/bin/tcpuart-daemon";
        Environment = "RUST_LOG=info";
        Restart = "on-failure";
      };
      Install.WantedBy = [ "default.target" ];
    };
  };
}
