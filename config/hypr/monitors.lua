-- NOIR — Monitor configuration
-- A plugin reload can reapply startup rules while HDMI already owns 0x0.
-- Only preserve a running single-HDMI layout. Cold starts and unplug
-- recovery retain their original panel rules.
local function externalOnly()
    local active = {}
    for _, m in ipairs(hl.get_monitors() or {}) do
        if m.enabled ~= false then table.insert(active, m.name) end
    end
    return #active == 1 and active[1] == "HDMI-A-1"
end
local keepExternal = externalOnly()

-- Internal laptop panel (HP Victus 15 eDP-1 @ 144 Hz)
hl.monitor({
    output   = "eDP-1",
    disabled = keepExternal,
    mode     = "1920x1080@144",
    position = "0x0",
    scale    = 1,
})

-- AOC Q27G4 external display (2560x1440 @ 144 Hz, extended right of eDP-1)
hl.monitor({
    output   = "desc:AOC Q27G4 1O0R8HA004290",
    disabled = false,
    mode     = "2560x1440@144",
    position = keepExternal and "0x0" or "1920x0",
    scale    = 1,
})

-- Fallback rule for any other display
hl.monitor({
    output   = "",
    disabled = false,
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

-- Compositor-native zero-output safeguard (recover eDP-1 and flush stale runtime rules)
local lastZeroRecoverAt = 0
local zeroRecoveryPending = false
local zeroReloadPending = false

local function extractMonitorName(mon)
    local t = type(mon)
    if t == "string" then
        return mon
    elseif t == "table" or t == "userdata" then
        local ok, n = pcall(function() return mon.name end)
        if ok and type(n) == "string" then
            return n
        end
    end
    return ""
end

local function isExplicitSyntheticName(name)
    if type(name) ~= "string" or name == "" then
        return false
    end
    return name == "FALLBACK" or string.match(name, "^HEADLESS%-") ~= nil
end

local function countRealMonitors(ignoreName)
    local mons = hl.get_monitors()
    local realCount = 0
    for _, m in ipairs(mons) do
        local name = extractMonitorName(m)
        local okEn, en = pcall(function() return m.enabled end)
        if name ~= "" and name ~= ignoreName and not isExplicitSyntheticName(name) and (not okEn or en ~= false) then
            realCount = realCount + 1
        end
    end
    return realCount
end

local function shiftOverlappingExternalsForReload()
    local mons = hl.get_monitors()
    local externals = {}
    local needsShift = false
    for _, m in ipairs(mons) do
        local name = extractMonitorName(m)
        local okEn, en = pcall(function() return m.enabled end)
        if name ~= "" and name ~= "eDP-1" and not isExplicitSyntheticName(name) and (not okEn or en ~= false) then
            if (m.x or 0) < 1920 then
                needsShift = true
            end
            table.insert(externals, m)
        end
    end
    if not needsShift then return end

    table.sort(externals, function(a, b)
        local ax, bx = a.x or 0, b.x or 0
        if ax == bx then return extractMonitorName(a) < extractMonitorName(b) end
        return ax < bx
    end)

    local cursorX = 1920
    local planned = {}
    for _, m in ipairs(externals) do
        local name = extractMonitorName(m)
        local scale = (m.scale and m.scale > 0) and m.scale or 1
        local lw = math.ceil((m.width or 1920) / scale)
        local hz = m.refresh_rate or 0
        local modeStr
        if (m.width or 0) > 0 and (m.height or 0) > 0 then
            if hz <= 0 then
                modeStr = string.format("%dx%d", m.width, m.height)
            elseif math.abs(hz - math.floor(hz + 0.5)) < 0.05 then
                modeStr = string.format("%dx%d@%d", m.width, m.height, math.floor(hz + 0.5))
            else
                modeStr = string.format("%dx%d@%.2f", m.width, m.height, hz)
            end
        else
            modeStr = "preferred"
        end
        table.insert(planned, {
            name = name,
            mode = modeStr,
            pos = string.format("%dx0", cursorX),
            scale = scale,
        })
        cursorX = cursorX + lw
    end

    for i = #planned, 1, -1 do
        local p = planned[i]
        hl.monitor({
            output   = p.name,
            disabled = false,
            mode     = p.mode,
            position = p.pos,
            scale    = p.scale,
        })
    end
end

hl.on("monitor.removed", function(removed)
    local removedName = extractMonitorName(removed)
    if isExplicitSyntheticName(removedName) then return end
    if zeroRecoveryPending or zeroReloadPending then return end
    zeroRecoveryPending = true
    hl.timer(function()
        zeroRecoveryPending = false
        local now = os.time()
        if (now - lastZeroRecoverAt) < 3 then return end
        if countRealMonitors(removedName) == 0 then
            lastZeroRecoverAt = now
            zeroReloadPending = true
            hl.monitor({
                output   = "eDP-1",
                disabled = false,
                mode     = "1920x1080@144",
                position = "0x0",
                scale    = 1,
            })
            hl.timer(function()
                zeroReloadPending = false
                shiftOverlappingExternalsForReload()
                local f = io.open((os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/noir-zero-recover.last", "w")
                if f then
                    f:write(os.date("%Y-%m-%dT%H:%M:%S") .. "\n")
                    f:close()
                end
                hl.exec_cmd("hyprctl reload")
            end, { timeout = 500, type = "oneshot" })
        end
    end, { timeout = 250, type = "oneshot" })
end)
