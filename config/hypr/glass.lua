-- Optional GRACE glass. A reload restores the default when disabled.
local home = os.getenv("HOME")
local function read(name)
    local f = io.open(home .. "/.local/state/noir/" .. name, "r")
    if not f then return end
    local value = f:read("*l")
    f:close()
    return value
end
if read("theme") ~= "grace" or read("glass") ~= "on" then return end

local current
local function refresh()
    local shader = home .. "/NOIR/grace/glass.frag"
    for _, monitor in ipairs(hl.get_monitors()) do
        local ws = monitor.active_workspace
        local special = monitor.active_special_workspace
        if (ws and ws.has_fullscreen) or (special and special.has_fullscreen) then
            shader = ""
            break
        end
    end
    if current ~= shader then
        hl.config({ decoration = { screen_shader = shader } })
        current = shader
    end
end

local pending = false
local function schedule()
    if pending then return end
    pending = true
    hl.timer(function()
        pending = false
        refresh()
    end, { timeout = 50, type = "oneshot" })
end
for _, event in ipairs({"window.fullscreen", "window.close", "workspace.active",
                         "monitor.added", "monitor.removed"}) do
    hl.on(event, schedule)
end
refresh()
