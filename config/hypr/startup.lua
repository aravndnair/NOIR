-- NOIR — Session startup
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP QT_QPA_PLATFORM QT_QPA_PLATFORMTHEME DISPLAY LANG")
    hl.exec_cmd("/usr/libexec/pam_kwallet_init")
    hl.exec_cmd("pidof kwalletd6 || kwalletd6")
    hl.exec_cmd("bash ~/NOIR/grace/control lock")
    hl.exec_cmd("pidof hypridle || hypridle")
    hl.exec_cmd("sh -c 'for _ in $(seq 1 25); do systemctl --user is-active --quiet hyprland-session.target && break; sleep 0.2; done; systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP QT_QPA_PLATFORM QT_QPA_PLATFORMTHEME DISPLAY LANG && systemctl --user start noir-shell.service'")
end)
