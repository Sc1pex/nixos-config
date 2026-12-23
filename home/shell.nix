# The terminal: Ghostty, fish, starship and tmux, with Git and SSH
{ pkgs, ... }:
let
  # Not in nixpkgs, so from GitHub. To update it: a newer rev, then the hash that the failed build prints.
  tmux2k = pkgs.tmuxPlugins.mkTmuxPlugin {
    pluginName = "tmux2k";
    version = "2026-10-24";
    rtpFilePath = "2k.tmux";
    src = pkgs.fetchFromGitHub {
      owner = "2kabhishek";
      repo = "tmux2k";
      rev = "999cd9ed2175c065ff496636b32f95c535beb68d";
      hash = "sha256-FRADr0sKPF3HL85cSM5gA0s7ZxytxSnlCy5uNydm5yU=";
    };
  };
in
{
  programs = {
    ghostty = {
      enable = true;
      enableFishIntegration = false; # Ghostty does this by itself for the shell it starts
      settings = {
        font-family = "GeistMono Nerd Font Mono";
        font-style = "Medium";
        font-style-bold = "Bold";
        font-style-italic = "Medium Italic";
        font-style-bold-italic = "Bold Italic";
        font-feature = "-liga";
        theme = "TokyoNight"; # until Dux has written its colours
        command = "fish";
        window-decoration = false;
        copy-on-select = false;
        working-directory = "home";
        window-inherit-working-directory = false;
        # Dux writes the background, text and cursor. The 16 terminal colours are the theme's own (system/themes.nix),
        # because Dux makes them from the accent, and then blue, magenta and cyan all look the same.
        config-file = [
          "?themes/dankcolors"
          "?themes/theme-palette"
        ];
        app-notifications = "no-config-reload";
      };
    };

    # Not the login shell, which stays bash. Ghostty, tmux, VS Code and Zed start fish themselves.
    fish = {
      enable = true;
      shellAliases.ls = "eza -la";
      interactiveShellInit = ''
        set -g fish_greeting
        # fish 4.3+ default theme leaves commands uncolored; keep the old blue
        set -g fish_color_command blue
      '';
    };

    git = {
      enable = true;
      settings.user = {
        name = "Sc1pex";
        email = "scipex.dev@gmail.com";
      };
    };

    ssh = {
      enable = true;
      enableDefaultConfig = false;
      settings.ociarm = {
        HostName = "arm-server";
        User = "ubuntu";
      };
    };

    starship = {
      enable = true;
      settings.container.disabled = true;
    };

    tmux = {
      enable = true;
      prefix = "C-Space";
      keyMode = "vi";
      mouse = true;
      baseIndex = 1; # windows and panes start at 1, not 0
      historyLimit = 100000;
      clock24 = true;
      terminal = "tmux-256color";
      plugins = with pkgs.tmuxPlugins; [
        sensible
        vim-tmux-navigator
        yank
        {
          plugin = tmux2k;
          extraConfig = ''
            set -g @tmux2k-theme "duo"
            set -g @tmux2k-icons-only true
            set -g @tmux2k-duo-bg "default"
            set -g @tmux2k-duo-fg "default"
            set -g @tmux2k-pane-border "brightblack"
            set -g @tmux2k-left-plugins " "
            set -g @tmux2k-window-list-alignment "left"
            set -g @tmux2k-right-plugins "cwd"
          '';
        }
      ];
      extraConfig = builtins.readFile ./tmux.conf;
    };
  };
}
