-- Windows stack like in GNOME.
--
-- Hyprland draws tiled windows below floating ones, always, and can't resize a tile that fills the
-- screen. So here every window floats, and "maximized" means it floats at the size of the screen.
-- Whichever window you use last is on top.
--
-- A window's state is kept as a tag on the window, so it survives a config reload.

local M       = {}
local STATES  = { full = "state-full", left = "state-left", right = "state-right" }
local restore = {} -- window -> size and position before it was maximized or put on one side

local function sel(w) return "address:" .. w.address end
local function run(dispatcher) hl.dispatch(dispatcher) end

local function xy(v) return v and (v.x or v[1]) or 0, v and (v.y or v[2]) or 0 end

local function state_of(w)
    local tags = w.tags
    if type(tags) == "string" then tags = { tags } end
    for _, tag in ipairs(tags or {}) do
        for state, name in pairs(STATES) do
            if tag == name or tag == name .. "*" then return state end
        end
    end
end

local function set_state(w, state)
    for name, tag in pairs(STATES) do
        run(hl.dsp.window.tag({ tag = (name == state and "+" or "-") .. tag, window = sel(w) }))
    end
end

local function screen_area(m)
    local width, height = m.width / m.scale, m.height / m.scale
    if m.transform % 2 == 1 then width, height = height, width end
    return m.x, m.y, math.floor(width + 0.5), math.floor(height + 0.5)
end

local function target_area(m, state)
    local x, y, w, h = screen_area(m)
    if state == "left" then return x, y, math.floor(w / 2), h end
    if state == "right" then return x + math.floor(w / 2), y, w - math.floor(w / 2), h end
    return x, y, w, h
end

local function set_area(w, x, y, width, height)
    local ax, ay = xy(w.at)
    local sx, sy = xy(w.size)
    if sx ~= width or sy ~= height then run(hl.dsp.window.resize({ x = width, y = height, window = sel(w) })) end
    if ax ~= x or ay ~= y or sx ~= width or sy ~= height then run(hl.dsp.window.move({ x = x, y = y, window = sel(w) })) end
end

-- Tell the app whether it is maximized, so it drops its shadow and rounded corners
local function tell_app(w, maximized)
    local client = maximized and 1 or 0
    if (w.fullscreen_client or 0) ~= client and (w.fullscreen or 0) == 0 then
        run(hl.dsp.window.fullscreen_state({ internal = 0, client = client, action = "set", window = sel(w) }))
    end
end

local function raise(w)
    run(hl.dsp.window.alter_zorder({ mode = "top", window = sel(w) }))
    -- picture-in-picture stays above everything
    for _, other in ipairs(hl.get_windows()) do
        if other.pinned and other.address ~= w.address then
            run(hl.dsp.window.alter_zorder({ mode = "top", window = sel(other) }))
        end
    end
end

local function on_real_workspace(w)
    return w and w.address and w.monitor and w.workspace and (w.workspace.id or 0) > 0
end

local function place(w, state)
    if not on_real_workspace(w) or (w.fullscreen or 0) > 1 then return end
    if w.floating and not state_of(w) then
        local x, y = xy(w.at)
        local width, height = xy(w.size)
        restore[w.address] = { x = x - w.monitor.x, y = y - w.monitor.y, w = width, h = height }
    end
    if not w.floating then run(hl.dsp.window.float({ action = "set", window = sel(w) })) end
    set_state(w, state)
    tell_app(w, true)
    set_area(hl.get_window(sel(w)) or w, target_area(w.monitor, state))
end

-- Size to go back to: the one from before, or a comfortable one in the middle of the screen
local function restore_area(w)
    local x, y, width, height = screen_area(w.monitor)
    local r = restore[w.address]
    if r and r.w < width and r.h < height then return x + r.x, y + r.y, r.w, r.h end
    local rw, rh = math.floor(width * 0.7), math.floor(height * 0.75)
    return x + math.floor((width - rw) / 2), y + math.floor((height - rh) / 2), rw, rh
end

local function unplace(w, keep_size)
    if not state_of(w) then return end
    local x, y, width, height = restore_area(w)
    set_state(w, nil)
    tell_app(w, false)
    if not keep_size then set_area(w, x, y, width, height) end
end

function M.maximize() local w = hl.get_active_window(); if w then place(w, "full") end end
function M.unmaximize() local w = hl.get_active_window(); if w then unplace(w) end end

-- Super+Left/Right: this window on that half, and the window you used before it on the other half
function M.side(side)
    return function()
        local w = hl.get_active_window()
        if not on_real_workspace(w) then return end
        local other_side = side == "left" and "right" or "left"
        local partner
        for _, other in ipairs(hl.get_windows()) do
            if other.address ~= w.address and other.workspace and other.workspace.id == w.workspace.id then
                local state = state_of(other)
                if state and (not partner or other.focus_history_id < partner.focus_history_id) then partner = other end
            end
        end
        if partner then
            place(partner, other_side)
            raise(partner)
        end
        place(w, side)
        raise(w)
    end
end

-- Keep maximized and side-by-side windows fitted when screens or sizes change
local function refit()
    for _, w in ipairs(hl.get_windows()) do
        local state = state_of(w)
        if state and on_real_workspace(w) and (w.fullscreen or 0) <= 1 then
            set_area(w, target_area(w.monitor, state))
        end
    end
end
local function refit_soon(delay) hl.timer(refit, { timeout = delay or 60, type = "oneshot" }) end

-- New windows open maximized. Dialogs and the small apps in hyprland.lua keep their own size.
local function adopt(w)
    if on_real_workspace(w) and not w.floating then place(w, "full") end
end

hl.on("window.open", function(w)
    if not w then return end
    adopt(w)
    if w.floating then raise(w) end
end)
hl.on("window.active", function(w)
    if w and w.address and w.floating then raise(w) end
end)
hl.on("window.close", function(w) if w and w.address then restore[w.address] = nil end end)
-- a game or video that leaves fullscreen
hl.on("window.fullscreen", function(w)
    if not w or not w.address then return end
    if (w.fullscreen or 0) == 0 then
        adopt(w)
        refit_soon()
    end
end)
-- the app's own maximize button, or a double click on its title bar
hl.on("window.update_state", function(w, changes)
    if not w or not changes or changes.maximized == nil then return end
    if state_of(w) then unplace(w) else place(w, "full") end
end)
hl.on("window.move_to_workspace", function() refit_soon() end)
hl.on("monitor.layout_changed", function() refit_soon(150) end)
hl.on("monitor.added", function() refit_soon(500) end)
hl.on("monitor.removed", function() refit_soon(500) end)

-- Windows that were already open when this was loaded
hl.timer(function()
    for _, w in ipairs(hl.get_windows()) do adopt(w) end
    refit()
end, { timeout = 100, type = "oneshot" })

-- Super + mouse ----------------------------------------------------------------

local function window_under_cursor()
    local cx, cy = xy(hl.get_cursor_pos())
    local best
    for _, w in ipairs(hl.get_windows()) do
        local x, y = xy(w.at)
        local width, height = xy(w.size)
        local visible = w.monitor and w.workspace and w.monitor.active_workspace and w.monitor.active_workspace.id == w.workspace.id
        if (visible or w.pinned) and cx >= x and cx < x + width and cy >= y and cy < y + height
            and (not best or w.focus_history_id < best.focus_history_id) then
            best = w
        end
    end
    return best, cx, cy
end

-- Runs just before Hyprland starts moving: a maximized window shrinks under the cursor, like in GNOME
function M.before_move()
    local w, cx, cy = window_under_cursor()
    if not w then return end
    run(hl.dsp.focus({ window = sel(w) }))
    if not state_of(w) then return end
    local x, y = xy(w.at)
    local width, height = xy(w.size)
    local _, _, rw, rh = restore_area(w)
    unplace(w, true)
    set_area(w, math.floor(cx - (cx - x) / width * rw), math.floor(cy - (cy - y) / height * rh), rw, rh)
end

-- Runs just before Hyprland starts resizing: a maximized window becomes a normal one of the same size
function M.before_resize()
    local w = window_under_cursor()
    if not w then return end
    run(hl.dsp.focus({ window = sel(w) }))
    unplace(w, true)
end

return M
