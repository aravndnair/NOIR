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

### Optional whole-screen glass

While in GRACE, press **Super + Shift + H** to toggle a saved screen shader.
It starts off. The shader curves the desktop, rounds the corners and darkens
the edges slightly without applying an amber tint. It pauses across all
outputs when a visible workspace reports fullscreen. Toggle it off for
windowed colour work or if the pointer looks offset. It adds a rendering
pass, so compare GPU use with it off and on before keeping it enabled.

To disable from a terminal, run
`echo off > ~/.local/state/noir/glass && hyprctl reload`.
NOIR and the pre-rendered artwork work independently of this option.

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

### Optional HDMI GPU comparison on Fedora

Run `bash grace/gpu-session install` from the repository to add a system-wide
**Hyprland (NOIR NVIDIA-first)** login choice. It copies the launch command
from Fedora's regular Hyprland session. Both themes work in either session.
With AMD and NVIDIA present and NVIDIA HDMI connected at login, it requests
NVIDIA first via AQ_DRM_DEVICES. Otherwise it uses automatic selection.
Hotplugging requires a new login to change this order.

Check the requested order with `bash grace/gpu-session status`. Compare idle
power and window switching in each session at the same refresh rate.
NVIDIA-first can increase power use. Choose regular Hyprland at login to
revert and run `bash grace/gpu-session remove` to uninstall the extra entry.
