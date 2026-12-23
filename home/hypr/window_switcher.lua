-- Alt+Tab like GNOME's: one press goes to the last window you used on this workspace, on any screen.
-- Pressing again within a second goes further back.
-- (Hyprland's own cycle_next does nothing in the monocle layout, and only sees one screen.)
local workspaces = require("shared_workspaces")

local M = {}
local list, index, presses = nil, 1, 0

function M.step(direction)
    return function()
        if not list then
            local ws = hl.get_active_workspace()
            if not ws or not ws.id or ws.id < 1 then return end
            local number = workspaces.number_of(ws.id)
            list, index = {}, 1
            for _, w in ipairs(hl.get_windows()) do
                local id = w.workspace and w.workspace.id or 0
                if id > 0 and workspaces.number_of(id) == number then table.insert(list, w) end
            end
            table.sort(list, function(a, b) return a.focus_history_id < b.focus_history_id end)
        end
        if #list > 1 then
            index = (index - 1 + direction) % #list + 1
            local target = list[index]
            if target and target.address then
                hl.dispatch(hl.dsp.focus({ window = "address:" .. target.address }))
            end
        end

        presses = presses + 1
        local this = presses
        hl.timer(function() if this == presses then list = nil end end, { timeout = 1000, type = "oneshot" })
    end
end

return M
