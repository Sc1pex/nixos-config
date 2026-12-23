# One list of themes for everything. You choose in Dux; VS Code, Neovim and Ghostty follow.
#   themes/apps.json   what each theme is called in each program
#   themes/dux/        the themes themselves, for Dux (and through it GNOME, KDE, Chromium and Dux's apps)
{ lib, pkgs, ... }:
let
  extension = package: id: "${package}/share/vscode/extensions/${id}";
  vscodeThemes = pkgs.runCommand "vscode-dux-themes" { } ''
    ${lib.getExe pkgs.python3Minimal} ${../themes/make-vscode-themes.py} \
      ${extension pkgs.vscode-extensions.catppuccin.catppuccin-vsc "catppuccin.catppuccin-vsc"} \
      ${extension pkgs.vscode-extensions.enkia.tokyo-night "enkia.tokyo-night"} \
      ${pkgs.vimPlugins.tokyonight-nvim} ${pkgs.vscode}/lib/vscode/resources/app/extensions/theme-defaults/themes \
      ${../themes/dux} $out
  '';
  # Only the 16 colours: background, text and cursor come from Dux
  palettes = pkgs.runCommand "terminal-palettes" { } ''
    mkdir $out
    ${lib.getExe pkgs.jq} -r '.[][].ghostty' ${../themes/apps.json} | while read -r name; do
      grep '^palette' "${pkgs.ghostty}/share/ghostty/themes/$name" > "$out/$name"
      # Corrections, where a colour was hard to read. The last one counts.
      cat "${../themes/ghostty}/$name" >> "$out/$name"
    done
  '';
  theme-sync = pkgs.writeShellScriptBin "theme-sync" ''
    exec ${lib.getExe pkgs.python3Minimal} ${../themes/theme-sync.py} ${../themes/apps.json} ${palettes}
  '';
in
{
  environment.systemPackages = [
    theme-sync
    # The themes are built in, so your own extensions folder stays yours
    (pkgs.vscode.overrideAttrs (old: {
      postInstall = (old.postInstall or "") + ''
        cp -r ${vscodeThemes} $out/lib/vscode/resources/app/extensions/dux-themes
      '';
    }))
  ];

  environment.etc."xdg/nvim/plugin/theme-from-dux.lua".source = pkgs.replaceVars ../themes/neovim.lua {
    catppuccin = pkgs.vimPlugins.catppuccin-nvim;
    tokyonight = pkgs.vimPlugins.tokyonight-nvim;
    vscode = pkgs.vimPlugins.vscode-nvim;
  };

  systemd.user = {
    services.theme-sync = {
      description = "Use Dux's theme in VS Code, Neovim and Ghostty";
      wantedBy = [ "graphical-session.target" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = lib.getExe theme-sync;
      };
      unitConfig.StartLimitIntervalSec = 0; # Dux can save several times in a row
    };
    paths.theme-sync = {
      wantedBy = [ "graphical-session.target" ];
      pathConfig.PathChanged = [
        "%h/.config/dms/settings.json"
        "%h/.local/state/dms/session.json"
      ];
    };
  };
}
