#!/usr/bin/env bash
set -e
NOIR_DIR="$(cd "$(dirname "$0")" && pwd)"
echo "==> Installing NOIR from $NOIR_DIR"

sudo dnf copr enable -y ashbuk/Hyprland-Fedora || true
sudo dnf install -y \
  hyprland xdg-desktop-portal-hyprland hyprlock hypridle \
  quickshell cava kitty wofi fastfetch btop htop jq \
  grim slurp wl-clipboard brightnessctl playerctl pavucontrol

mkdir -p ~/.config/{hypr,kitty,wofi,fastfetch,btop/themes,gtk-3.0,gtk-4.0,systemd/user} \
         ~/.local/share/color-schemes ~/.local/bin

cp -f "$NOIR_DIR/dotfiles/hypr/hyprland.lua" ~/.config/hypr/hyprland.lua
ln -sf "$NOIR_DIR/config/hypr/hyprlock.conf" ~/.config/hypr/hyprlock.conf
ln -sf "$NOIR_DIR/config/hypr/hypridle.conf" ~/.config/hypr/hypridle.conf
cp -f "$NOIR_DIR/dotfiles/kitty/kitty.conf" ~/.config/kitty/kitty.conf
cp -f "$NOIR_DIR/dotfiles/wofi/"* ~/.config/wofi/
cp -f "$NOIR_DIR/dotfiles/fastfetch/config.jsonc" ~/.config/fastfetch/config.jsonc
cp -f "$NOIR_DIR/dotfiles/btop/btop.conf" ~/.config/btop/btop.conf
cp -f "$NOIR_DIR/dotfiles/btop/themes/noir.theme" ~/.config/btop/themes/noir.theme
cp -f "$NOIR_DIR/dotfiles/color-schemes/NOIR.colors" ~/.local/share/color-schemes/NOIR.colors
cp -f "$NOIR_DIR/dotfiles/gtk-3.0/gtk.css" ~/.config/gtk-3.0/gtk.css
cp -f "$NOIR_DIR/dotfiles/gtk-4.0/gtk.css" ~/.config/gtk-4.0/gtk.css
cp -f "$NOIR_DIR/dotfiles/bin/"* ~/.local/bin/
chmod +x ~/.local/bin/noir-fetch ~/.local/bin/noir-block-clock ~/.local/bin/noir-shell ~/.local/bin/noir-shell-preflight ~/.local/bin/noir-recover
cp -f "$NOIR_DIR/dotfiles/systemd/user/noir-shell.service" ~/.config/systemd/user/noir-shell.service
systemctl --user daemon-reload 2>/dev/null || true

FF_PROF=$(ls -d ~/.config/mozilla/firefox/*.default-release ~/.mozilla/firefox/*.default-release 2>/dev/null | head -n 1 || true)
if [ -n "$FF_PROF" ] && [ -d "$NOIR_DIR/dotfiles/firefox" ]; then
    mkdir -p "$FF_PROF/chrome"
    cp -f "$NOIR_DIR/dotfiles/firefox/"* "$FF_PROF/chrome/" 2>/dev/null || true
    grep -q 'legacyUserProfileCustomizations.stylesheets' "$FF_PROF/user.js" 2>/dev/null || \
      printf 'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);\nuser_pref("ui.systemUsesDarkTheme", 1);\nuser_pref("browser.startup.homepage", "about:newtab");\nuser_pref("browser.startup.page", 1);\n' >> "$FF_PROF/user.js"
fi

mkdir -p ~/.local/state/noir
if [[ ! -e ~/.local/state/noir/theme ]]; then echo "noir on" > ~/.local/state/noir/theme; fi
Hyprland --verify-config
echo "==> NOIR installed! Log out and select Hyprland."
