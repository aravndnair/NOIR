# GRACE for NOIR

For an existing NOIR installation in ~/NOIR, start with a clean checkout.

    cd ~/NOIR
    git fetch origin grace
    git switch grace
    sudo dnf install ImageMagick pipewire-utils curl
    bash grace/setup --artwork

The --artwork option downloads the five credited works, verifies SHA-256
hashes and builds the local images. These files are ignored by Git.
For a new installation, run install.sh on this branch before setup.

Setup initializes the theme and replaces ~/.local/bin/noir-fetch. Back up
any edits to that helper first. Keep the stock Hyprland Lua entry point
and hypridle symlink. Log out and back in. No full reinstall is needed.

* Super + H toggles the saved theme. Application content keeps its normal colors.
* Super + Alt + H or the button beneath the GRACE clock toggles unlock audio.
  Muting stops the current clip and persists across sessions.
* Super + Return and Super + D launch amber Kitty and Wofi. Existing windows
  retain their own palettes. Run noir-fetch in Kitty for the amber portrait of
  [Malenia by Christian Angel](https://www.artstation.com/artwork/Ea441N).
* Super + L locks. The startup, idle and Quick Settings locks use the same hook.
  Bare hyprlock started outside NOIR does not trigger audio.

Requires pw-play (Fedora pipewire-utils), systemd user services, awk and flock.
GRACE starts with sound enabled. One synthetic Flite demo plays per unlock.
To replace demos put your own PCM WAV clips under ~/.local/state/noir/voices/
named margit.wav, maliketh.wav, midra.wav, malenia.wav, igon.wav and optionally
mohg.wav. Playback is limited to 30 seconds. No game recordings are bundled.
If Hyprlock changes its verbose unlock message the hook stays silent.

Run bash grace/test.sh for isolated logic tests. Verify in a real session
with hyprctl configerrors, then lock, unlock, mute and repeat. If the shader
fails, switch back with Super + H or write "noir off" to
~/.local/state/noir/theme from a TTY and restart your session.

## Desktop artwork

[Queen Marika the Eternal, Wallpaper Abyss 1395741](https://wall.alphacoders.com/big.php?i=1395741)
is the 1920×1080 input. The Qt shader renders a six-level Bayer pattern at
two screen pixels per cell at scale 1. The wallpaper shader adds local
scanlines, vignette and grain. Do not use a processed preview as the input.
To rebuild the included Qt shader with Qt 6.8 Shader Baker run

    qsb --glsl '300 es,330' -o grace/amber.frag.qsb grace/amber.frag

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
visualizer. Opening either panel never triggers dialogue.

## Portrait download warnings

ArtStation may serve different encodings. Setup accepts verified SHA-256
digests per portrait and tries the alternate copy after a failed download or
checksum mismatch. If both fail, setup keeps the installed portrait or shows
an amber emblem. Run `bash grace/artwork` later to retry. A failed verification
of either required wallpaper still stops installation.
