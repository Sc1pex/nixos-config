-- Alt+Tab like GNOME's: one press goes to the last window you used on this workspace, on any screen.
-- Pressing again within a second goes further back.
-- (Hyprland's own cycle_next does nothing in the monocle layout, and only sees one screen.)
local workspaces = require("shared_workspaces")

local FIRST, NEXT = 30, 200 -- how far the fingers move for the first window, and for each one after it
local FLICK = 250 -- a swipe shorter than this (ms) only goes to the last window, however fast it is

local M = {}
local list, index, presses = nil, 1, 0

-- The windows on this workspace, last used first
local function recent()
    local windows = {}
    local ws = hl.get_active_workspace()
    if not ws or not ws.id or ws.id < 1 then return windows end
    local number = workspaces.number_of(ws.id)
    for _, w in ipairs(hl.get_windows()) do
        local id = w.workspace and w.workspace.id or 0
        if id > 0 and workspaces.number_of(id) == number then table.insert(windows, w) end
    end
    table.sort(windows, function(a, b) return a.focus_history_id < b.focus_history_id end)
    return windows
end

local function focus(w)
    if w and w.address then hl.dispatch(hl.dsp.focus({ window = "address:" .. w.address })) end
end

function M.step(direction)
    return function()
        list, index = list or recent(), list and index or 1
        if #list > 1 then
            index = (index - 1 + direction) % #list + 1
            focus(list[index])
        end

        presses = presses + 1
        local this = presses
        hl.timer(function() if this == presses then list = nil end end, { timeout = 1000, type = "oneshot" })
    end
end

-- The same with a swipe: either way goes to the last window, further goes further back, and lifting the fingers picks it
function M.swipe()
    local windows, side, moved, back, furthest, started = {}, nil, 0, 0, 0, 0
    return {
        start = function(e) windows, side, moved, back, furthest, started = recent(), nil, 0, 0, 0, e.time_ms end,
        update = function(e)
            moved = moved + e.delta.x
            if #windows < 2 or not side and math.abs(moved) < FIRST then return end
            side = side or (moved > 0 and 1 or -1)
            local limit = e.time_ms - started < FLICK and FIRST or FIRST + NEXT * (#windows - 1)
            moved = side * math.min(side * moved, limit)
            local now = math.max(0, math.min(math.floor((side * moved - FIRST) / NEXT) + 1, #windows - 1))
            if now ~= back then
                back, furthest = now, math.max(furthest, now)
                focus(windows[back + 1])
            end
        end,
        finish = function()
            if furthest < 2 then return end
            for i = furthest + 1, 1, -1 do focus(windows[i]) end -- the windows passed on the way keep their order
            focus(windows[back + 1])
        end,
    }
end

return M
