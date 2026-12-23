-- Neovim starts these when the program is there. lua_ls, clangd and jdtls come from neovim.nix, rust_analyzer from
-- rustup. Add others, like zls, to a project's flake: then their version fits that project's compiler.
vim.lsp.enable({ 'lua_ls', 'clangd', 'jdtls', 'rust_analyzer', 'zls' })

-- Prefer a plain src/ folder over .git so lab dirs without a build file get the right source root.
vim.lsp.config('jdtls', {
    root_markers = {
        { 'mvnw',      'gradlew', 'settings.gradle', 'settings.gradle.kts' },
        { 'build.xml', 'pom.xml', 'build.gradle',    'build.gradle.kts' },
        'src',
        '.git',
    },
    -- Only applies to folders without a build file
    settings = { java = { project = { sourcePaths = { 'src' } } } },
})

require('lazydev').setup()

-- Enable Format on Save natively via LSP
vim.api.nvim_create_autocmd("BufWritePre", {
    callback = function(args)
        -- This calls the native LSP formatting function before saving
        pcall(vim.lsp.buf.format, { bufnr = args.buf })
    end,
})
