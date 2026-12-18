# GRACE for NOIR

For an existing NOIR installation in ~/NOIR, start with a clean checkout.

    cd ~/NOIR
    git fetch origin grace
    git switch grace
    sudo dnf install gcc ImageMagick pipewire-utils curl
    bash grace/setup --artwork

The --artwork option downloads the six credited works, verifies SHA-256
hashes and builds the local images. These files are ignored by Git.
For a new installation, run install.sh on this branch before setup.

Setup initializes the theme and replaces ~/.local/bin/noir-fetch. Back up
any edits to that helper first. Keep the stock Hyprland Lua entry point
and hypridle symlink. Log out and back in. No full reinstall is needed.

* Super + H toggles the saved theme. Application content keeps its normal colors.
* Super + Return and Super + D launch amber Kitty and Wofi. Existing windows
  retain their own palettes. Run noir-fetch in Kitty for the amber portrait of
  [Malenia by Christian Angel](https://www.artstation.com/artwork/Ea441N).
* Super + L locks. The startup, idle and Quick Settings locks use the same hook.

Run bash grace/test.sh for isolated logic tests. Verify in a real session
with hyprctl configerrors, then lock and unlock. If the wallpaper
fails, switch back with Super + H or write "noir" to
~/.local/state/noir/theme from a TTY and restart your session.

## Margit and CRT curvature

In GRACE, Super + D places [Margit, the Fell Omen](https://eldenring.wiki.fextralife.com/Margit,+the+Fell+Omen)
to the left of Wofi. If the verified portrait is unavailable, search still opens
at its original width. Run `bash grace/artwork --launcher` to fetch the portrait and rebuild
the wallpapers. The renderer bakes lens distortion and curved scanlines into
the artwork, leaving launcher text, videos and games undistorted.

### Live CRT curvature (`noir_crt` Hyprland plugin)

While in GRACE, press **Super + Shift + H** to toggle live whole-screen CRT barrel curvature without triggering a `hyprctl reload`. It starts off and persists the saved setting in `~/.local/state/noir/glass`.

- **Base barrel curvature**: [grace/glass.frag](grace/glass.frag) applies subtle curvature (`vec2(0.025, 0.032)`) with `fwidth` boundary anti-aliasing, preserving center sharpness, natural application/video colors, no vignette, no rounded corner masks, and no global tint.
- **Custom Hyprland C++ plugin (`noir_crt`)**: [grace/crt-plugin/noir_crt.cpp](grace/crt-plugin/noir_crt.cpp) preserves `debug:damage_tracking = 2` (expanding render damage and `finalDamage` margins to eliminate black-line artifacts without disabling damage tracking), applies inverse-warp KMS hardware cursor compensation (`hardwareCursorsInUse = true`), and automatically bypasses the shader whenever any visible or special workspace enters fullscreen, restoring cleanly on exit.
- **Theme preference preservation**: Toggling between NOIR and GRACE with **Super + H** disables curvature while in NOIR without overwriting `~/.local/state/noir/glass`, restoring your saved preference when returning to GRACE.

#### Rolling CRT scanline

Version 1.1 adds a narrow tracking band with a small horizontal shift. It
crosses the screen in three seconds, then rests for nine. The plugin requests
redraws for the old and new bands during each sweep. Earlier idle benchmarks
used curvature alone. Expect extra rendering during motion.

After updating from 1.0, save your work and run
`bash ~/NOIR/grace/crt-plugin/manage.sh rebuild` in your Hyprland session.
Loading the plugin can reload monitor rules once. Check your layout afterward.
With curvature enabled, use `hyprctl noir-crt scan off` for static glass or
`hyprctl noir-crt scan on` to resume the sweep. The preference persists.
The band shifts all channels together and changes brightness locally.
Fullscreen bypass suspends both effects.

**Super + H** updates the theme, borders and plugin state live. It does
not reload monitor rules, enable the laptop panel or call the display helper.
Manual display controls and HDMI disconnect recovery remain independent.

Install, load, rebuild, or remove the plugin with [grace/crt-plugin/manage.sh](grace/crt-plugin/manage.sh):

```bash
bash ~/NOIR/grace/crt-plugin/manage.sh install    # build & install ~/.local/lib/noir/noir_crt.so
bash ~/NOIR/grace/crt-plugin/manage.sh load       # ABI-verified load (also invoked at startup)
bash ~/NOIR/grace/crt-plugin/manage.sh status     # inspect ABI match and live plugin state
bash ~/NOIR/grace/crt-plugin/manage.sh rebuild    # rebuild against an updated Hyprland package
bash ~/NOIR/grace/crt-plugin/manage.sh unload     # unload live plugin
bash ~/NOIR/grace/crt-plugin/manage.sh uninstall  # unload, remove binary, reset glass state
```

#### Plugin ABI compatibility & safe fallback

- `manage.sh` records Hyprland's live `abiHash` (`commit` + Aquamarine, Hyprutils, Hyprgraphics, Hyprcursor, and Hyprlang ABI versions) to `~/.local/lib/noir/noir_crt.abi` and refuses to load a binary built for a different ABI. `PLUGIN_INIT` also checks `__hyprland_api_get_hash() == __hyprland_api_get_client_hash()`.
- If Hyprland updates and the ABI changes, startup and **Super + Shift + H** fall back cleanly to flat rendering (`screen_shader = ""`, `damage_tracking = 2`) without crashing until you run `bash ~/NOIR/grace/crt-plugin/manage.sh rebuild`.
- **Emergency disable** (terminal or TTY): `hyprctl noir-crt off`, or unload completely with `bash ~/NOIR/grace/crt-plugin/manage.sh unload`.
- **Troubleshooting**:
  - Build headers and matching Fedora debugsource/SRPM files are cached in `~/.cache/noir-crt-build/` (downloaded with `dnf download`, no root required). If a Hyprland update hits an ABI mismatch, run `bash ~/NOIR/grace/crt-plugin/manage.sh rebuild`.
  - To toggle KMS hardware cursor alignment compensation independently for comparison, run `hyprctl noir-crt cursor off` / `hyprctl noir-crt cursor on`.

NOIR and the pre-rendered artwork work independently of this plugin.

## Desktop artwork

[Queen Marika the Eternal, Wallpaper Abyss 1395741](https://wall.alphacoders.com/big.php?i=1395741)
is the 1920×1080 input. Setup uses GCC and ImageMagick to render static
1920×1080 and 2560×1440 wallpapers locally. The clock remains live.
To upgrade an existing GRACE installation without downloading artwork again, run

    sudo dnf install gcc ImageMagick
    bash grace/render
    systemctl --user restart noir-shell.service

The dashboard skips nvidia-smi when the NVIDIA display adapter reports
runtime suspension. An active external display may keep it awake.

Artwork redistribution rights have not been verified. Keep the artwork local
until you have permission to publish it.

## CRT Elden Ring layout

Marika occupies the middle 60% of the screen with a soft edge fade.
The lock screen uses [Maliketh by EdrSantandr](https://wall.alphacoders.com/big.php?i=1248290)
in a right-hand inset. The 2560×1440 PNG includes amber dithering,
bloom, grain and scanlines, independent of compositor shader availability.
The lock controls occupy the dark left side.

## Dashboard and player

The GRACE system panel shows [Promised Consort Radahn by Gavin Wynford](https://www.artstation.com/artwork/mAoqEv).
The history graph samples the existing CPU (cream) and GPU (orange) readings
every three seconds and keeps 20 samples. Its newest reading is on the right.

Expand the top island and select MIDRA. Click [Midra by Anato Finnstark](https://www.artstation.com/artwork/nJYl6X)
to show the current album cover if available. Click again to restore the portrait.
Changing the album URL resets the portrait. The bars below use NOIR's audio
visualizer.

## Portrait download warnings

ArtStation may serve different encodings. Setup accepts verified SHA-256
digests per portrait and tries the alternate copy after a failed download or
checksum mismatch. If both fail, setup keeps the installed portrait or shows
an amber emblem. Run `bash grace/artwork` later to retry. A failed verification
of either required wallpaper still stops installation.

### HDMI GPU routing & hardware cursors (`Hyprland (NOIR NVIDIA-first)`)

Run `bash grace/gpu-session install` from the repository to add a system-wide
**Hyprland (NOIR NVIDIA-first)** login choice. It copies the launch command
from Fedora's regular Hyprland session while keeping regular Hyprland as an
AMD-primary fallback. Both NOIR and GRACE themes work in either session.
With AMD and NVIDIA present and NVIDIA HDMI connected at login, it sets
`AQ_DRM_DEVICES` to prefer the NVIDIA DRM device first; otherwise it uses
automatic selection. Hotplugging requires a new login to change this order.

In [config/hypr/appearance.lua](config/hypr/appearance.lua):
- `cursor.no_hardware_cursors = 0` is enabled automatically when `AQ_DRM_DEVICES`'s primary card has PCI vendor `0x10de` (NVIDIA), keeping the AMD fallback at its safe default.
- `render.direct_scanout = 0` is preserved explicitly because direct scanout triggers KMS framebuffer modifier import failures (`drmModeAddFB2WithModifiers` on `XB24`) with NVIDIA `615.78.08` during fullscreen Vulkan apps.

On RTX 3050 Mobile + 2560 × 1440 @ 144 Hz (`HDMI-A-1`), switching from AMD-primary (38–42% SM during 125 Hz mouse movement) to NVIDIA-first with hardware cursors drops 125 Hz mouse movement utilization to **7% SM** (4.53–4.61 W, NVIDIA `P8`), and to **9% SM** (6.14–6.49 W, `P8`) with live `noir_crt` CRT curvature enabled under `damage_tracking = 2`. Physical HDMI unplug recovery from External-only mode was verified under NVIDIA-first + `noir_crt` (`eDP-1` recovers natively via compositor hotplug before the 120s rollback deadline, and HDMI reconnect restores 2560 × 1440 @ 144 Hz cleanly).

Check the active order with `bash grace/gpu-session status`. Choose regular Hyprland at SDDM to revert immediately, or run `bash grace/gpu-session remove` to uninstall the session entry.
