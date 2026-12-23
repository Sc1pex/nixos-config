# Neovim: the program, its plugins and the language servers. The settings themselves are Lua files in ./nvim.
#
# To try something without rebuilding, work on a copy:
#   cp -rL --no-preserve=mode ~/.config/nvim ~/.config/nvim-test && NVIM_APPNAME=nvim-test nvim
# When you like it, make the same change in ./nvim.
{ config, pkgs, ... }:
let
  # Not in nixpkgs, so from GitHub. To update it: a newer rev, then the hash that the failed build prints.
  nvim-tmux-navigation = pkgs.vimUtils.buildVimPlugin {
    pname = "nvim-tmux-navigation";
    version = "2024-02-06";
    src = pkgs.fetchFromGitHub {
      owner = "alexghergh";
      repo = "nvim-tmux-navigation";
      rev = "4898c98702954439233fdaf764c39636681e2861";
      hash = "sha256-CxAgQSbOrg/SsQXupwCv8cyZXIB7tkWO+Y6FDtoR8xk=";
    };
  };
in
{
  programs.neovim = {
    enable = true;
    vimAlias = true;
    initLua = builtins.readFile ./nvim/init.lua;

    plugins = with pkgs.vimPlugins; [
      # looks. The theme chosen in Dux is loaded on top of this one, see system/themes.nix
      tokyonight-nvim
      nvim-web-devicons
      # finding and moving
      fzf-lua
      harpoon2
      oil-nvim
      nvim-tmux-navigation
      # editing
      blink-cmp
      nvim-autopairs
      cutlass-nvim
      undotree
      # languages
      nvim-lspconfig
      nvim-treesitter.withAllGrammars
      lazydev-nvim
      elixir-tools-nvim
      # git
      neogit
      # used by harpoon, neogit and elixir-tools
      plenary-nvim
    ];

    # Only Neovim sees these. A version from a project's flake goes before them.
    extraPackages = with pkgs; [
      lua-language-server
      clang-tools # clangd
      jdt-language-server # brings its own Java
      fzf
    ];
  };

  xdg.configFile = {
    "nvim/lua".source = ./nvim/lua;
    "nvim/after".source = ./nvim/after;
  };

  # The same plugins for the copy described at the top
  xdg.dataFile."nvim-test/site/pack/hm".source = config.xdg.dataFile."nvim/site/pack/hm".source;
}
