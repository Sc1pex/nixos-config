# General tools only. Libraries and compilers a project needs go in that project's own flake.
{ pkgs, ... }:
{
  programs = {
    fish.enable = true;
    git.enable = true;
    direnv.enable = true; # loads a project's flake when you enter its folder
    virt-manager.enable = true;
  };

  environment.variables.EDITOR = "nvim";

  # Programs installed with cargo, uv and similar
  environment.localBinInPath = true;
  environment.extraInit = ''
    export PATH="$HOME/.cargo/bin:$PATH"
  '';

  virtualisation = {
    libvirtd.enable = true;
    docker.enable = true;
    podman.enable = true;
  };

  environment.systemPackages = with pkgs; [
    # editors. Neovim is in home/neovim.nix, fish, starship and tmux in home/shell.nix
    claude-code
    zed-editor
    jetbrains-toolbox
    # shell
    btop
    htop
    eza
    fd
    ripgrep
    hyperfine
    cloc
    gh
    curl
    wget
    unar
    p7zip
    distrobox
    rclone
    powertop
    jq
    killall
    # languages
    rustup
    nodejs_26
    pnpm
    uv
    beamPackages.elixir
    openjdk
    gcc
    gnumake
    cmake
    ninja
    gdb
    # documents, media, hardware
    pandoc
    typst
    yt-dlp
    ffmpeg
    minicom
    dfu-util
    wimlib
  ];
}
