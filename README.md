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

## GPU Performance, NVIDIA-First & Live CRT Benchmarks

Tested on **ASUS / AMD Cezanne iGPU + NVIDIA RTX 3050 Mobile 4 GB**, **Fedora 45**, **NVIDIA driver `615.78.08`**, **Hyprland `0.57.2` (Lua)**, and an external **AOC Q27G4 (`HDMI-A-1`) at `2560 × 1440 @ 144 Hz`** using controlled 125 Hz `/dev/uinput` mouse motion on an empty workspace (`nvidia-smi` unaveraged per-second/500 ms sampling, never masked by telemetry smoothing).

### 1. Session Routing, Hardware Cursors & Direct Scanout

- `config/hypr/appearance.lua` automatically sets `cursor.no_hardware_cursors = 0` when `AQ_DRM_DEVICES`'s primary card has PCI vendor `0x10de` (NVIDIA), while leaving AMD-primary fallback sessions at default cursor settings.
- `render.direct_scanout = 0` is set explicitly: enabling `direct_scanout` (`1` or `2`) with fullscreen `vkcube` on NVIDIA `615.78.08` causes `drmModeAddFB2WithModifiers` KMS import failures on `XB24` and swapchain thrashing (`~58.4–58.8%` Hyprland CPU, `P0 1980 MHz`, `30.29–30.52 W`).

| Session & Cursor Mode (`damage_tracking = 2`, Shader OFF) | Idle GPU | 125 Hz Mouse GPU | Power (125 Hz) | P-State / Clocks | Hyprland CPU | Notes |
| --- | ---: | ---: | ---: | --- | ---: | --- |
| AMD-primary (`card1:card0`, default SW cursor) | 0% | 38–40% | 8.34–12.53 W | `P0` 1080–1342 MHz | — | `amd_irq = 128/s` |
| AMD-primary (`no_hardware_cursors = 0`) | 0% | 40–42% | 13.09–27.02 W | `P0` 1417–1987 MHz | — | Cross-GPU blit overhead |
| NVIDIA-first (`card0:card1`, SW cursor `no_hw = 2`) | 0% | 9% | 4.55–4.68 W | `P8` 210 / 375 MHz | 16.1–16.4% | `amd_irq = 0/s` |
| NVIDIA-first + HW cursor (`no_hw = 0`, `ds = 0`) | 0% | **7%** | **4.53–4.61 W** | `P8` 210 / 375 MHz | **13.5%** | `hardwareCursorsInUse = true` |

**NVIDIA-first session installation & rollback:**

```bash
bash ~/NOIR/grace/gpu-session install   # adds SDDM/DM entry "Hyprland (NOIR NVIDIA-first)"
bash ~/NOIR/grace/gpu-session status    # checks active card order
bash ~/NOIR/grace/gpu-session remove    # uninstalls the extra login entry
```

To fall back immediately without uninstalling, select regular **Hyprland** at login.

### 2. GRACE Live CRT Plugin (`noir_crt`) vs Native Screen Shader

Native `decoration:screen_shader` with geometric barrel distortion creates horizontal/vertical black lines under `debug:damage_tracking = 2` because Hyprland clears pixels outside the scissor/damage box before the post-pass. `grace/crt-plugin/noir_crt.cpp` hooks `CHyprOpenGLImpl::end` and expands `damage` / `finalDamage` margins (`38 px` in 1.2 at `2560 × 1440`) while keeping `damage_tracking = 2` enabled, compensating KMS hardware cursor coordinates (`CPointerManager::getCursorPosForMonitor`), and applying the filter to fullscreen apps while enabled.

| Curvature Configuration (NVIDIA-first, `2560×1440 @ 144 Hz`, HW Cursor) | Idle GPU | 125 Hz Mouse GPU | Power (125 Hz) | P-State | Hyprland CPU | Hyprland VRAM |
| --- | ---: | ---: | ---: | --- | ---: | ---: |
| Shader OFF (`damage_tracking = 2`) | 0% | 8–9% | 6.50–6.56 W | `P8` | 17.9% | 95 MB |
| Native `glass.frag` + `damage_tracking = 1` | 0% | 36–43% | 9.15–9.30 W | `P5` | 22.3% | 111 MB (+16 MB) |
| **`noir_crt.so` + `damage_tracking = 2` (permanent)** | **0%** | **9%** | **6.14–6.49 W** | **`P8`** | 20.6% | 111 MB (+16 MB) |

**CPU, VRAM & ABI Compatibility Tradeoffs:**
- In the original curvature-only benchmark, enabling `noir_crt.so` allocated Hyprland's offscreen screen-shader framebuffer (**+16 MB VRAM**, `95 → 111 MB`) and added ~`2–3%` Hyprland CPU overhead during active 125 Hz mouse motion while keeping the GPU in `P8` (`210/375 MHz`) and idle utilization at `0%`.
- The plugin validates exact Hyprland ABI compatibility (`abiHash` / `__hyprland_api_get_hash()`) in both `grace/crt-plugin/manage.sh` and `PLUGIN_INIT`. After Hyprland upgrades, startup falls back safely to flat rendering until you run `bash ~/NOIR/grace/crt-plugin/manage.sh rebuild` (use `install` / `unload` / `uninstall` / `status` to manage).

### 3. GRACE Margit Launcher, Artwork & Physical HDMI Recovery

- **Margit Launcher & Pre-rendered Artwork**: In GRACE (`Super + H`), `Super + D` displays dithered amber Margit artwork beside Wofi (`bash ~/NOIR/grace/artwork --launcher`), and pre-rendered CRT wallpapers avoid continuous idle shader cost.
- **Physical HDMI Unplug Recovery**: Verified under NVIDIA-first + `noir_crt.so` + `External only` (`HDMI-A-1` `2560×1440 @ 144 Hz`): physically disconnecting HDMI triggered compositor-native `eDP-1` recovery (`noir-zero-recover.last`) automatically before the 120-second rollback deadline, and reconnecting HDMI restored `2560×1440 @ 144 Hz`, hardware cursors, `damage_tracking = 2`, and all NOIR surfaces cleanly with zero crashes.

### 4. Idle Widget Telemetry Verification

The shared NOIR and GRACE system panel updates resource rows in place and skips bar animations on refresh. Earlier 3-second idle telemetry spikes dropped from 51% peak (18.1% mean) to **0%** across 20 consecutive `nvidia-smi --loop=1` samples (~4.5 W idle).

### GRACE display controls

**Super + H** switches themes without reapplying the monitor layout.
**Super + Shift + H** toggles the [amber CRT filter](GRACE.md#rolling-crt-scanline)
in GRACE, including fullscreen video and games. Rebuild the plugin for version
1.2. Earlier performance figures exclude glow, dithering and the moving band.

## The Isle Evrima on external HDMI

The optional [Steam wrapper](gaming/evrima) is for AppID 376210 on the NOIR
Hyprland session. It uses Python 3, Linux pidfds, hyprctl and the systemd user
manager. With NOIR installed in `~/NOIR`, run `chmod +x ~/NOIR/gaming/evrima`.
No persistent service or Proton installation is required by the wrapper.

In Steam → The Isle → Properties → General, save the previous launch options.
For this installation, replace the field with this single line, keeping the
existing game arguments after `%command%`:

```text
/home/aravindnairu/NOIR/gaming/evrima %command% -fullscreen -ResX=1920 -ResY=1080
```

Adjust the absolute path for a different account. Steam supplies the command
and AppID. The wrapper forwards the argument vector without shell evaluation.
Keep MangoHud out of the launch options. To uninstall, restore the previous
Steam field after exiting the game.

With HDMI-A-1 as the only active output, the transient `noir-evrima.service`
saves the live mode, position, scale, CRT and sweep state, and GRACE cursor
information under `$XDG_RUNTIME_DIR/noir-evrima/`. It switches to the base
cursor when GRACE is active and verifies 1920×1080 at 119.88 Hz with hardware
cursors before Steam proceeds. Use a normal unrotated output. Laptop-only
and multi-display sessions pass through without display or theme changes.
The wrapper does not change the power profile, GPU order, direct scanout,
game settings or Proton prefix.

### Recovery and troubleshooting

The guard waits on the wrapper's Linux pidfd while the wrapper waits for
Steam's command. There is no five-minute gameplay cutoff. After command
exit or wrapper death, the guard checks for surviving Proton, anti-cheat
and game processes and Hyprland game windows. It requires 12 continuous
seconds without a match before systemd runs recovery via `ExecStopPost`.
Setup failures trigger recovery directly. If a helper hangs after the game
closes, use the emergency command below.

The launcher sets both the monitor description and HDMI-A-1 rules together.
Recovery checks the actual mode, position, scale, transform and hardware
cursors at 3 and 10 seconds, with up to three attempts. Allow about 22
seconds after the last process exits for normal recovery to finish.
CRT, sweep and cursor restoration are retried independently. NOIR handles
HDMI unplug. Recovery leaves an active laptop or extended layout alone.
Avoid changing themes or monitor layouts during play.

For immediate restoration in the same Hyprland session, run:

```bash
~/NOIR/gaming/evrima --restore
```

This explicitly stops the guard without killing Steam or the game and
bypasses the handoff wait. Use it after the game closes. Failed recovery
keeps `$XDG_RUNTIME_DIR/noir-evrima/restore.json` for a retry. Repeating the
command after successful restoration leaves the desktop unchanged.
Check `journalctl --user -u noir-evrima.service -n 40` and `hyprctl monitors`.
If startup fails, confirm the HDMI mode is advertised, the user manager is
available, and GRACE has its original cursor saved in
`~/.local/state/noir/cursor.restore` when the filter is active. An existing
launcher blocks duplicates. A saved state from a different compositor
session is never applied automatically.

## Roadmap

- **Stage 5 — Responsive Scaling**: Proportional scaling above the `1920x1080` laptop visual reference (`NoirWallpaper` / `BlockClock` and display-size safeguards) with zero change to `1080p` appearance.
- **Display Mode Management (Remaining UI Controls)**: Core `Extend`, `External only`, and `Laptop only` switching via `noir-display`, Quick Settings `Displays`, independent timed rollback, and automatic HDMI-unplug recovery are implemented; resolution/refresh-rate selection and persistent per-monitor preferences remain planned.

---

## Known Deferred Issues

- **NOIR-BUG-002**: Intermittent tiled-window content-resizing lag.
- **NOIR-BUG-003**: New dock launches use separate systemd user scopes. Older applications still inside `noir-shell.service` can close on restart. Check `systemd-cgls --user-unit=noir-shell.service` and save work before restarting.
