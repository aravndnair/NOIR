-- NOIR — Session startup
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("pidof hyprlock || hyprlock")
    hl.exec_cmd("pidof hypridle || hypridle")
    hl.exec_cmd("quickshell -p " .. os.getenv("HOME") .. "/NOIR")
end)
