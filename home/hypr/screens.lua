-- Screens, and what closing the lid does

local M = {}

-- Laptop panel (Samsung ATNA60HR08): HDR described by hand, values from its own display data.
-- HDR is on unless switched off in quick settings. It can't just switch on when needed: programs like
-- Chromium only offer HDR when the screen is already in it.
local panel = {
    output              = "eDP-1",
    mode                = "2880x1800@120",
    position            = "auto",
    scale               = 1.5,
    bitdepth            = 10,
    supports_wide_color = 1,
    supports_hdr        = 1,
    max_luminance       = 1107,
    max_avg_luminance   = 497,
    min_luminance       = 0.0002,
    sdr_max_luminance   = 203, -- brightness of normal, non-HDR white
    sdr_min_luminance   = 0.0002,
}

-- Remembered between sessions: the file exists while HDR is switched off
local hdr_off_file = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/hyprland-hdr-off"
local function hdr_on()
    local f = io.open(hdr_off_file)
    if f then f:close() end
    return f == nil
end

local function apply_panel()
    panel.cm = hdr_on() and "hdr" or "auto"
    panel.disabled = false -- Hyprland keeps "disabled" from before unless told otherwise
    hl.monitor(panel)
end

-- Used by the HDR switch in quick settings
function toggle_hdr()
    return function()
        if hdr_on() then
            local f = io.open(hdr_off_file, "w")
            if f then f:close() end
        else
            os.remove(hdr_off_file)
        end
        apply_panel()
    end
end

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
apply_panel()
-- the Dell stays without HDR
hl.monitor({ output = "desc:Dell Inc. DELL G2724D", mode = "2560x1440@165", position = "auto-left", scale = 1 })

local function other_screen()
    for _, m in ipairs(hl.get_monitors()) do
        if m.name ~= panel.output and m.name ~= "FALLBACK" then return true end
    end
    return false
end

local function lid_closed()
    local f = io.open("/proc/acpi/button/lid/LID/state") or io.open("/proc/acpi/button/lid/LID0/state")
    if not f then return false end
    local state = f:read("*a")
    f:close()
    return state:find("closed") ~= nil
end

local function panel_is_on()
    for _, m in ipairs(hl.get_monitors()) do
        if m.name == panel.output then return true end
    end
    return false
end

-- Lid closed with another screen connected: turn the panel off and carry on, like GNOME.
-- Without another screen, the system suspends by itself.
local function update(closed)
    local want_on = not (closed and other_screen())
    if want_on == panel_is_on() then return end
    if want_on then apply_panel() else hl.monitor({ output = panel.output, disabled = true }) end
end

local function check_soon()
    hl.timer(function() update(lid_closed()) end, { timeout = 500, type = "oneshot" })
end
hl.bind("switch:on:Lid Switch",  function() update(true) end,  { locked = true })
hl.bind("switch:off:Lid Switch", function()
    update(false)
    check_soon() -- once more, in case the screen was still waking up
end, { locked = true })

hl.on("monitor.added", check_soon)
hl.on("monitor.removed", function()
    -- Soon, because the laptop may suspend right after this. But not at once: switching the panel on
    -- while the other screen is still being removed makes Hyprland lose all windows.
    hl.timer(function()
        if not other_screen() then update(false) end
    end, { timeout = 20, type = "oneshot" })
    check_soon()
end)
check_soon()

return M
