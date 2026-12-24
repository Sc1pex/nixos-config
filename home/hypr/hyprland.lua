-- Hyprland, set up to work like GNOME did

require("screens")

-- Look: no animations, gaps, borders or rounding, and a black background ----
hl.config({
    general    = { gaps_in = 0, gaps_out = 0, border_size = 0, layout = "monocle" },
    decoration = { rounding = 0, shadow = { enabled = false }, blur = { enabled = false } },
    animations = { enabled = false },
    misc       = { mouse_move_focuses_monitor = false, disable_hyprland_logo = true, force_default_wallpaper = 0, background_color = 0xff000000 },
    ecosystem  = { no_donation_nag = true, no_update_news = true },
    xwayland   = { force_zero_scaling = true },
    cursor     = { enable_hyprcursor = false, no_warps = true }, -- the normal pointer, and only you move it
    input      = {
        kb_layout    = "us,ro",
        kb_variant   = ",std",
        follow_mouse   = 2, -- a click focuses a window; scrolling works on whatever is under the cursor
        focus_on_close = 2, -- closing a window goes back to the one used before it
        touchpad     = { natural_scroll = true, tap_to_click = true, clickfinger_behavior = true },
    },
    gestures   = {
        workspace_swipe_create_new   = false,
        workspace_swipe_cancel_ratio = 0.3,
    },
})
-- Older (X11) apps draw themselves at 150%, like the laptop screen
hl.on("hyprland.start", function() hl.exec_cmd("echo Xft.dpi: 144 | xrdb -merge") end)

-- mpv dims HDR video without this
hl.window_rule({ name = "mpv-hdr", match = { class = "^(mpv)$" }, tonemap = "off" })

-- Windows that float instead of filling the screen
local floating = {
    { class = "^(dev\\.duxlabs\\.shell)$",         size = "1100 800" }, -- Dux settings
    { class = "^(.*[Aa]udio[Rr]elay.*)$",            size = "1000 720" },
    { class = "^(org\\.gnome\\.Calculator)$" },
    { class = "^(org\\.gnome\\.Settings)$",        size = "1100 800" },
    { class = "^(org\\.gnome\\.NautilusPreviewer)$" },
    { class = "^(org\\.kde\\.kdeconnect.*)$",      size = "900 700" },
    { class = "^(xdg-desktop-portal-gtk)$",          size = "1000 700" }, -- open and save dialogs
    { class = "^(com\\.github\\.tchx84\\.Flatseal)$", size = "1100 800" },
    { class = "^(chrome-nngceckbapebfimnlniiiahkandclblb.*)$" }, -- Bitwarden's window in Chromium
}
for i, w in ipairs(floating) do
    hl.window_rule({ name = "floating-" .. i, match = { class = w.class }, float = true, center = true, size = w.size })
end
hl.window_rule({ name = "steam-dialogs", match = { class = "^(steam)$", title = "negative:^(Steam|Steam Big Picture Mode)$" }, float = true })
-- An app that maximizes itself is handled in stacking.lua instead
hl.window_rule({ name = "own-maximize", match = { class = ".*" }, suppress_event = "maximize" })
-- Picture-in-picture video stays on top on every workspace
hl.window_rule({ name = "picture-in-picture", match = { title = "^(Picture-in-Picture|Picture in picture)$" }, float = true, pin = true })

-- Shortcuts ----------------------------------------------------------------
local mod = "SUPER"
local workspaces = require("shared_workspaces")
local windows    = require("window_switcher")
local stacking   = require("stacking")

local function run(cmd) return hl.dsp.exec_cmd("uwsm app -- " .. cmd) end
local function dms(args) return hl.dsp.exec_cmd("dms ipc call " .. args) end

-- Touchpad: three fingers sideways switch windows like Alt+Tab, four follow your fingers to the next workspace.
-- Up with either opens the overview, down closes it.
local function on_start(dispatcher) return { start = function() hl.dispatch(dispatcher) end } end
hl.gesture({ fingers = 3, direction = "horizontal", action = windows.swipe() })
hl.gesture({ fingers = 4, direction = "horizontal", action = "workspace" })
for fingers = 3, 4 do
    hl.gesture({ fingers = fingers, direction = "up",   action = on_start(dms("hypr openOverview")) })
    hl.gesture({ fingers = fingers, direction = "down", action = on_start(dms("hypr closeOverview")) })
end

-- Tap Super: overview
hl.bind(mod .. " + Super_L", dms("hypr toggleOverview"), { release = true })

for i = 1, workspaces.count do
    hl.bind(mod .. " + " .. i,         workspaces.go(i))
    hl.bind(mod .. " + SHIFT + " .. i, workspaces.move_window(i))
end

hl.bind(mod .. " + Return",    run("ghostty"))
hl.bind(mod .. " + W",         run("flatpak run app.zen_browser.zen"))
hl.bind(mod .. " + SHIFT + W", run("chromium"))
hl.bind(mod .. " + E",         run("dfiles open --new-window"))
hl.bind(mod .. " + SHIFT + C", hl.dsp.window.close())
hl.bind("ALT + Tab",           windows.step(1))
hl.bind("ALT + SHIFT + Tab",   windows.step(-1))
hl.bind(mod .. " + space",     hl.dsp.exec_cmd("hyprctl switchxkblayout all next"))
hl.bind(mod .. " + comma",     dms("settings toggle"))
hl.bind(mod .. " + V",         dms("clipboard toggle"))
hl.bind(mod .. " + L",         dms("lock lock"))

-- Print opens the panel for screenshots and recordings, and stops a recording
hl.bind("Print",         hl.dsp.exec_cmd("dms ipc call capture toggle"))
hl.bind("CTRL + SHIFT + ALT + R", hl.dsp.exec_cmd("dms ipc call capture video"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("dms screenshot full"))
hl.bind("ALT + Print",   hl.dsp.exec_cmd("dms screenshot window"))

local held = { locked = true, repeating = true }
hl.bind("XF86AudioRaiseVolume",  dms("audio increment 5"), held)
hl.bind("XF86AudioLowerVolume",  dms("audio decrement 5"), held)
hl.bind("XF86AudioMute",         dms("audio mute"), { locked = true })
hl.bind("XF86AudioMicMute",      dms("audio micmute"), { locked = true })
hl.bind("XF86MonBrightnessUp",   dms([[brightness increment 5 ""]]), held)
hl.bind("XF86MonBrightnessDown", dms([[brightness decrement 5 ""]]), held)
hl.bind("XF86AudioPlay",         dms("mpris playPause"), { locked = true })
hl.bind("XF86AudioNext",         dms("mpris next"), { locked = true })
hl.bind("XF86AudioPrev",         dms("mpris previous"), { locked = true })

-- As in GNOME: Super+Up maximizes, Super+Down goes back to the size before, Super+Left/Right puts windows side by side
hl.bind(mod .. " + up",    stacking.maximize)
hl.bind(mod .. " + down",  stacking.unmaximize)
hl.bind(mod .. " + left",  stacking.side("left"))
hl.bind(mod .. " + right", stacking.side("right"))

-- Move the window to the screen on that side
for key, side in pairs({ left = "l", right = "r", up = "u", down = "d" }) do
    hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ monitor = side }))
end

-- Super and the left button moves a window, the right button resizes it, maximized ones too
hl.bind(mod .. " + mouse:272", stacking.before_move)
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", stacking.before_resize)
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- What you change on Dux's Displays, Input and Cursor pages is saved in these files.
-- Its layout file is left out on purpose: it would bring gaps, borders and rounding back.
require("dms.outputs")
require("dms.input")
require("dms.cursor")
