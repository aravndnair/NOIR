-- NOIR — Core keybindings
local mainMod  = "SUPER"
local terminal = "bash ~/NOIR/grace/control terminal"
local menu     = "bash ~/NOIR/grace/control menu"

-- Applications & window controls
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + D",      hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + Q", function()
    local w = hl.get_active_window()
    if w and w.address:match("^0x%x+$") then
        hl.exec_cmd(("python3 ~/NOIR/config/hypr/quit_app.py %d %s"):format(w.pid, w.address))
    end
end)

-- A title-bar close can unmap a tray app without going through Super+Q.
local trayApps = {
    ["org.telegram.desktop"] = "telegram", telegramdesktop = "telegram",
    ["telegram-desktop"] = "telegram", spotify = "spotify",
    ["com.spotify.client"] = "spotify", steam = "steam",
}
hl.on("window.close", function(w)
    local app = trayApps[w.class:lower()] or trayApps[w.initial_class:lower()]
    if app and w.pid > 0 then
        hl.exec_cmd(("python3 ~/NOIR/config/hypr/quit_app.py --closed %d %s"):format(w.pid, app))
    end
end)

hl.bind(mainMod .. " + F",      hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind(mainMod .. " + V",      hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + P",      hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J",      hl.dsp.layout("togglesplit"))

-- Lock screen
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("bash ~/NOIR/grace/control lock"))

-- Emergency display recovery (restore laptop panel and reload safe monitor rules)
hl.bind(mainMod .. " + SHIFT + F8", function()
    local f = io.open((os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/noir-emergency-f8.last", "w")
    if f then
        f:write(os.date("%Y-%m-%dT%H:%M:%S") .. "\n")
        f:close()
    end

    -- Shift any active external monitors out of [0, 1920) before re-enabling eDP-1 at 0x0
    local mons = hl.get_monitors()
    local externals = {}
    local needsShift = false
    for _, m in ipairs(mons) do
        local name = m.name or ""
        if name ~= "" and name ~= "eDP-1" and name ~= "FALLBACK" and not string.match(name, "^HEADLESS%-") and m.enabled then
            if (m.x or 0) < 1920 then
                needsShift = true
            end
            table.insert(externals, m)
        end
    end

    if needsShift then
        table.sort(externals, function(a, b)
            local ax, bx = a.x or 0, b.x or 0
            if ax == bx then return (a.name or "") < (b.name or "") end
            return ax < bx
        end)
        local cursorX = 1920
        local planned = {}
        for _, m in ipairs(externals) do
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
                name = m.name,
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

    hl.monitor({
        output   = "eDP-1",
        disabled = false,
        mode     = "1920x1080@144",
        position = "0x0",
        scale    = 1,
    })
    hl.exec_cmd("hyprctl reload")
end, { locked = true })

-- Clean exit back to login manager (SDDM / KDE fallback)
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))

-- Focus navigation
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

-- Workspaces 1–5
for i = 1, 5 do
    hl.bind(mainMod .. " + " .. i, hl.dsp.focus({ workspace = i, on_current_monitor = true }))
    hl.bind(mainMod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end

-- Mouse move/resize
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Audio, brightness, and media keys
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })

hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })

-- NOIR screenshots (region & fullscreen -> clipboard + ~/Pictures/Screenshots)
hl.bind("Print",                    hl.dsp.exec_cmd("noir-shot region"))
hl.bind(mainMod .. " + Shift + P",  hl.dsp.exec_cmd("noir-shot region"))
hl.bind(mainMod .. " + Print",      hl.dsp.exec_cmd("noir-shot full"))

hl.bind(mainMod .. " + H", hl.dsp.exec_cmd("bash ~/NOIR/grace/control toggle"))
hl.bind(mainMod .. " + SHIFT + H", hl.dsp.exec_cmd("bash ~/NOIR/grace/control glass"))
