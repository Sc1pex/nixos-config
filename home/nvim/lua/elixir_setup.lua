local elixir = require("elixir")
local elixirls = require("elixir.elixirls")

elixir.setup({
  nextls = { enable = false },
  -- Enables the Credo linter natively. With a fixed version it doesn't have to ask GitHub at every start.
  credo = { enable = true, version = '0.3.0' },
  elixirls = {
    -- From the project's flake, so it fits the project's Elixir. Start Neovim inside the project's folder.
    enable = vim.fn.executable('elixir-ls') == 1,
    cmd = 'elixir-ls',
    settings = elixirls.settings({
      dialyzerEnabled = false, -- Can be slow, enable if you use Dialyzer heavily
      enableTestLenses = false,
    }),
    on_attach = function(client, bufnr)
      -- Because you are using Neovim 0.12, your default LSP keybindings 
      -- (like gd, gr, K) will automatically apply here too!
    end,
  }
})