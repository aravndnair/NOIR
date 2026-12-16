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

## Idle GPU usage

The shared NOIR and GRACE system panel now updates resource rows in place and skips bar animations on refresh. **GPU AVG** shows the mean of three NVIDIA utilization readings taken one second apart.

On an RTX 3050 Mobile running Fedora 45 and Hyprland 0.57.2 at 2560 × 1440 and 144 Hz, idle spikes previously appeared every three seconds. After the panel update, all 20 samples in the follow-up test read 0%. Both tests used the NVIDIA-first session and recorded `nvidia-smi` directly, independently of the widget.

| Idle measurement over 20 seconds | Before | After |
| --- | ---: | ---: |
| Peak GPU utilization | 51% | 0% |
| Mean GPU utilization | 18.1% | 0% |
| Mean GPU power draw | ~4.6 W | ~4.5 W |

To repeat the test, leave the mouse and keyboard untouched until the results appear. Saving the readings to a file keeps the terminal from redrawing during sampling.

```bash
log=$(mktemp)
timeout 20s nvidia-smi --query-gpu=utilization.gpu,power.draw,clocks.gr \
  --format=csv --loop=1 > "$log"
cat "$log"
```

These results cover one idle desktop. GPU activity during window switching or playback can still vary.

## Roadmap

- **Stage 5 — Responsive Scaling**: Proportional scaling above the `1920x1080` laptop visual reference (`NoirWallpaper` / `BlockClock` and display-size safeguards) with zero change to `1080p` appearance.
- **Display Mode Management**: Monitor-independent `Extend`, `External only`, and `Laptop only` modes, Quick Settings `Displays` controls (monitor detection, resolution/refresh selection, persistent preferences), and automatic laptop display recovery if an external monitor disconnects while in external-only mode.

---

## Known Deferred Issues

- **NOIR-BUG-002**: Intermittent tiled-window content-resizing lag.
- **NOIR-BUG-003**: New dock launches use separate systemd user scopes. Older applications still inside `noir-shell.service` can close on restart. Check `systemd-cgls --user-unit=noir-shell.service` and save work before restarting.
