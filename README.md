**GRACE branch** — See [setup and controls](GRACE.md) for the amber CRT theme.

# NOIR — Monochrome Hyprland + Quickshell Desktop (Fedora)

A custom monochrome desktop environment built from scratch for Fedora Linux using **Hyprland (0.57.2 Lua)** and **Quickshell (QML/JS)**.

Everything in this repo is custom built by me, none of these are forked or generated from any templates.

---

## Multi-Monitor Architecture (Stage 4 Baseline)

- **Per-Monitor Component Rendering (`Variants` + `Scope`)**: All six desktop components instantiate cleanly per active display in `shell.qml` and recover automatically across physical monitor connect/disconnect transitions:
  - `NoirWallpaper` (`components/NoirWallpaper.qml`)
  - `WorkspaceBar` (`components/WorkspaceBar.qml`) — monitor-local active indicator, occupied-workspace tracking, and cross-monitor indicator
  - `NoirDock` (`dock/NoirDock.qml`) — independent vertical dock per screen with self-contained `Quickshell.Io` imports
  - `SystemPanel` (`dashboard/SystemPanel.qml`) — shared hardware telemetry and single-process `cava` audio visualizer
  - `DynamicIsland` (`island/DynamicIsland.qml`) — independent per-display expand/collapse with synchronized media controls, OSD, and notifications (`NOIR-BUG-001` notification QObject lifetime fix preserved in `services/NotificationService.qml`)
  - `QuickSettings` (`dashboard/QuickSettings.qml`) — independent panel open/minimize states synchronized across shared system controls
- **Focused-Monitor Workspace Navigation**:
  - `Super + 1–5` and `WorkspaceBar` clicks dispatch `on_current_monitor = true` (`config/hypr/keybinds.lua`), bringing the requested workspace to the focused/clicked monitor (or atomically swapping if already visible on another display) while preserving `Super + Shift + 1–5` window movement.
  - A centralized `16 ms` coalescing `Hyprland.onRawEvent` sync in `shell.qml` keeps unfocused monitor indicators and occupancy states synchronized without duplicate refreshes.
- **Systemd Supervision & Session Safety**:
  - `noir-shell.service` + `noir-shell-preflight` (scoped strictly to `XDG_CURRENT_DESKTOP=Hyprland`, keeping KDE Plasma isolated) and `config/hypr/startup.lua` environment import.
  - `noir-shell` (`status`, `start`, `stop`, `restart`, `logs`) and `noir-recover` (`dotfiles/bin/`, `dotfiles/systemd/user/noir-shell.service`).

---

## Reinstall on a Fresh Fedora System

```bash
git clone https://github.com/aravndnair/NOIR.git ~/NOIR
cd ~/NOIR && ./install.sh
```

Day-to-day shell service helpers installed by `./install.sh`:

```bash
noir-shell status
noir-shell restart
noir-shell logs
```

---

## Roadmap

- **Stage 5 — Responsive Scaling**: Proportional scaling above the `1920x1080` laptop visual reference (`NoirWallpaper` / `BlockClock` and display-size safeguards) with zero change to `1080p` appearance.
- **Display Mode Management**: Monitor-independent `Extend`, `External only`, and `Laptop only` modes, Quick Settings `Displays` controls (monitor detection, resolution/refresh selection, persistent preferences), and automatic laptop display recovery if an external monitor disconnects while in external-only mode.

---

## Known Deferred Issues

- **NOIR-BUG-002**: Intermittent tiled-window content-resizing lag.
- **NOIR-BUG-003**: Dock-launched applications inheriting `noir-shell.service`'s cgroup (`KillMode=control-group`), causing them to terminate when the shell service is stopped or restarted.
