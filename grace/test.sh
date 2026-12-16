#!/usr/bin/env bash
set -euo pipefail
testRoot=$(mktemp -d)
export HOME="$testRoot"
trap 'rm -rf "$testRoot"' EXIT
ln -s "$(cd "$(dirname "$0")/.." && pwd)" "$HOME/NOIR"
export PATH="$HOME:$PATH"
for name in pidof hyprctl hyprlock kitty wofi; do
    cat >"$HOME/$name" <<'MOCK'
#!/usr/bin/env bash
case ${0##*/} in
pidof) exit 1 ;;
hyprlock) echo "$*" >> "$HOME/locks"; exit "${STATUS:-0}" ;;
esac
MOCK
    chmod +x "$HOME/$name"
done
control="$HOME/NOIR/grace/control"
state="$HOME/.local/state/noir/theme"
"$control" lock
"$control" toggle
[[ $(cat "$state") == grace ]]
"$control" lock
"$control" terminal
"$control" glass
[[ $(cat "$HOME/.local/state/noir/glass") == on ]]
"$control" glass
[[ $(cat "$HOME/.local/state/noir/glass") == off ]]
"$control" menu
echo 'grace off' > "$state"
if STATUS=1 "$control" lock; then exit 1; fi
"$control" toggle
[[ $(cat "$state") == noir ]]
"$control" lock
printf '\n-c %s\n-c %s\n\n' "$HOME/NOIR/grace/lock.conf" "$HOME/NOIR/grace/lock.conf" | diff - "$HOME/locks"
echo 'Theme and lock checks passed'

# Exercise the optional session without system files or a display manager.
source "$HOME/NOIR/grace/gpu-session"
sys=$HOME/drm
dev=$HOME/dev
mkdir -p "$sys"/card{1,10}/device "$sys/card10-HDMI-A-1" "$dev"
touch "$dev"/card{1,10}
echo 0x10de > "$sys/card10/device/vendor"
echo 0x1002 > "$sys/card1/device/vendor"
echo connected > "$sys/card10-HDMI-A-1/status"
order=$(gpu_order "$sys" "$dev")
[[ $order == "$dev/card10:$dev/card1" ]]
[[ $(launch_session "$order" bash -c 'echo "$AQ_DRM_DEVICES $1"' _ 'two words') == "$order two words" ]]
echo disconnected > "$sys/card10-HDMI-A-1/status"
[[ -z $(gpu_order "$sys" "$dev") ]]
[[ $(export AQ_DRM_DEVICES=old; launch_session "" bash -c 'echo "${AQ_DRM_DEVICES-auto}"') == auto ]]
echo connected > "$sys/card10-HDMI-A-1/status"
unlink "$dev/card1"
[[ -z $(gpu_order "$sys" "$dev") ]]
echo 'GPU session tests passed'

# Exercise the launcher without depending on locally downloaded portraits.
export HOME="$HOME/launcher"
mkdir -p "$HOME/NOIR/grace"
cp "$control" "$HOME/NOIR/grace/"
cp "$(dirname "$control")/style.css" "$HOME/NOIR/grace/"
cat > "$HOME/wofi" <<'MOCK'
#!/usr/bin/env bash
echo "$*"
while (( $# )); do
    if [[ $1 == --style ]]; then cat "$2"; break; fi
    shift
done
MOCK
chmod +x "$HOME/wofi"
export PATH="$HOME:$PATH"
"$control" toggle
[[ $("$control" menu) == *"GRACE // SEARCH"* ]]
echo fixture > "$HOME/NOIR/grace/margit.png"
launcher=$("$control" menu)
[[ $launcher == *"--width 686"* && $launcher == *"file://$HOME/NOIR/grace/margit.png"* ]]
"$control" toggle
[[ $("$control" menu) == "--show drun" ]]
echo 'Launcher tests passed'
