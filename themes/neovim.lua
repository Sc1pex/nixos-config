-- Neovim follows the theme chosen in Dux. This runs after your own init.lua, so nothing there has to change.
-- To keep a theme of your own instead, put this in init.lua:  vim.g.follow_dux_theme = false
if vim.g.follow_dux_theme == false then return end

local state = (vim.env.XDG_STATE_HOME or (vim.env.HOME .. "/.local/state")) .. "/theme-sync"
local bundled = { catppuccin = "@catppuccin@", tokyonight = "@tokyonight@", vscode = "@vscode@" }
local current

local function apply()
    local file = io.open(state .. "/neovim.json")
    if not file then return end
    local text = file:read("*a")
    file:close()
    if text == current then return end
    local ok, theme = pcall(vim.json.decode, text)
    if not ok then return end
    current = text

    local name = theme.colorscheme:match("^%a+")
    -- your own copy of the theme is used if you have one
    if #vim.api.nvim_get_runtime_file("lua/" .. name .. "/init.lua", false) == 0 then
        vim.opt.runtimepath:append(bundled[name])
    end
    if name == "catppuccin" then
        local accent = theme.accent
        require("catppuccin").setup({
            custom_highlights = function(c)
                local a = c[accent]
                if not a then return {} end
                return {
                    CursorLineNr = { fg = a }, FloatBorder = { fg = a }, FloatTitle = { fg = a }, WinSeparator = { fg = a },
                    TabLineSel = { fg = c.base, bg = a }, FzfLuaBorder = { fg = a }, FzfLuaTitle = { fg = a },
                    BlinkCmpMenuBorder = { fg = a }, BlinkCmpDocBorder = { fg = a }, BlinkCmpLabelMatch = { fg = a, bold = true },
                }
            end,
        })
    end
    local set, problem = pcall(vim.cmd.colorscheme, theme.colorscheme)
    if not set then vim.notify("Theme from Dux: " .. problem, vim.log.levels.WARN) end
    if set and type(theme.colour) == "string" then
        for _, group in ipairs({ "CursorLineNr", "FloatBorder", "FloatTitle", "WinSeparator", "FzfLuaBorder", "FzfLuaTitle",
            "BlinkCmpMenuBorder", "BlinkCmpDocBorder", "BlinkCmpLabelMatch" }) do
            local look = vim.api.nvim_get_hl(0, { name = group, link = false })
            look.fg = theme.colour
            vim.api.nvim_set_hl(0, group, look)
        end
    end
end

apply()
-- open windows follow at once
vim.fn.mkdir(state, "p")
local watch = vim.uv.new_fs_event()
if watch then watch:start(state, {}, vim.schedule_wrap(apply)) end
