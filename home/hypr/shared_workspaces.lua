-- Workspaces shared by all screens, like GNOME.
--
-- In Hyprland a workspace belongs to one screen. So workspace 3 is really 3 on the
-- first screen, 13 on the second, 23 on the third, and they always switch together,
-- however the switch was made (keys, overview, bar, focusing a window).

local COUNT  = 8
local STRIDE = 10

local M      = {}
local slots  = {} -- screen name -> 0, 1, 2...
local rules  = {}
local last   = 1
local settling = true -- screens are changing: ignore the switches Hyprland makes by itself

local function number_of(id) return (id - 1) % STRIDE + 1 end
local function slot_of(id) return math.floor((id - 1) / STRIDE) end

local function screens()
    local list = {}
    for _, m in ipairs(hl.get_monitors()) do
        if m.name ~= "FALLBACK" and not m.is_mirror then table.insert(list, m) end
    end
    return list
end

local function sync(number)
    last = number
    for _, m in ipairs(screens()) do
        local slot = slots[m.name]
        local want = slot and slot * STRIDE + number
        if want and not (m.active_workspace and m.active_workspace.id == want) then
            m:set_workspace(want)
        end
    end
end

-- True when the screens are the ones refresh() last saw
local function screens_known()
    local count, known = 0, 0
    for _, m in ipairs(screens()) do
        if not slots[m.name] then return false end
        count = count + 1
    end
    for _ in pairs(slots) do known = known + 1 end
    return count == known
end

-- Runs when a screen is plugged in or unplugged
local function refresh()
    local list = screens()
    if #list == 0 then return end
    table.sort(list, function(a, b)
        local x, y = slots[a.name] or 99, slots[b.name] or 99
        if x ~= y then return x < y end
        return a.id < b.id
    end)

    for _, rule in ipairs(rules) do rule:set_enabled(false) end
    slots, rules = {}, {}
    for i, m in ipairs(list) do
        slots[m.name] = i - 1
        for n = 1, COUNT do
            table.insert(rules, hl.workspace_rule({
                workspace  = tostring((i - 1) * STRIDE + n),
                monitor    = m.name,
                persistent = true,
            }))
        end
    end

    -- Windows from a screen that is gone keep their workspace number
    for _, w in ipairs(hl.get_windows()) do
        local id = w.workspace and w.workspace.id or 0
        if id > 0 and slot_of(id) >= #list then
            hl.dispatch(hl.dsp.window.move({ workspace = number_of(id), window = "address:" .. w.address, follow = false }))
        end
    end
    sync(last)
    settling = false
end

local function refresh_soon()
    settling = true
    hl.timer(refresh, { timeout = 200, type = "oneshot" })
end

-- The real workspace for a number, on the screen in use
function M.id(number)
    local m = hl.get_active_monitor()
    return (m and slots[m.name] or 0) * STRIDE + number
end

function M.go(number)
    return function() hl.dispatch(hl.dsp.focus({ workspace = M.id(number) })) end
end

function M.move_window(number)
    return function() hl.dispatch(hl.dsp.window.move({ workspace = M.id(number) })) end
end

hl.on("workspace.active", function(ws)
    local m = ws and ws.monitor
    if not m or ws.special or not ws.id or ws.id < 1 or not slots[m.name] then return end
    if settling or not screens_known() then return end
    if slot_of(ws.id) == slots[m.name] and number_of(ws.id) <= COUNT then sync(number_of(ws.id)) end
end)
hl.on("monitor.added", refresh_soon)
hl.on("monitor.removed", refresh_soon)
refresh_soon()

M.count = COUNT
M.number_of = number_of
return M
