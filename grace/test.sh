#!/usr/bin/env bash
set -euo pipefail
testRoot=$(mktemp -d)
export HOME="$testRoot"
export XDG_DATA_HOME="$HOME/.local/share" HYPRCURSOR_THEME=Breeze HYPRCURSOR_SIZE=32
trap 'rm -rf "$testRoot"' EXIT
ln -s "$(cd "$(dirname "$0")/.." && pwd)" "$HOME/NOIR"
export PATH="$HOME:$PATH"
for name in pidof hyprctl hyprlock kitty wofi; do
    cat >"$HOME/$name" <<'MOCK'
#!/usr/bin/env bash
case ${0##*/} in
pidof) exit 1 ;;
hyprlock) echo "$*" >> "$HOME/locks"; exit "${STATUS:-0}" ;;
hyprctl)
    echo "$*" >> "$HOME/hyprctl.log"
    case "${1:-} ${2:-}" in
    "plugin list")
        if [[ ${MOCK_CRT_LOADED:-1} == 1 ]]; then
            echo "Plugin noir-crt by NOIR:"
        else
            echo "no plugins loaded"
        fi ;;
    "noir-crt refresh") echo ok ;;
    "noir-crt toggle")
        state="$HOME/.local/state/noir/glass"
        mkdir -p "$(dirname "$state")"
        val=on
        if [[ -f $state && $(<"$state") == on ]]; then val=off; fi
        printf '%s\n' "$val" > "$state" ;;
    esac ;;
esac
MOCK
    chmod +x "$HOME/$name"
done
control="$HOME/NOIR/grace/control"
state="$HOME/.local/state/noir/theme"
"$control" lock
"$control" toggle
[[ $(cat "$state") == grace ]]
grep -q '^eval .*ff9d32ff' "$HOME/hyprctl.log"
grep -qx 'noir-crt refresh' "$HOME/hyprctl.log"
! grep -qE 'reload|monitor|plugin load' "$HOME/hyprctl.log" || exit 1
"$control" lock
"$control" terminal
: > "$HOME/hyprctl.log"
"$control" glass
[[ $(cat "$HOME/.local/state/noir/glass") == on ]]
grep -qx 'setcursor NOIR-Amber 32' "$HOME/hyprctl.log"
[[ -s $XDG_DATA_HOME/icons/NOIR-Amber/cursors/default ]]
"$control" toggle
[[ $(tail -1 "$HOME/hyprctl.log") == 'setcursor Breeze 32' ]]
"$control" toggle
[[ $(tail -1 "$HOME/hyprctl.log") == 'setcursor NOIR-Amber 32' ]]
"$control" glass
[[ $(tail -1 "$HOME/hyprctl.log") == 'setcursor Breeze 32' ]]
[[ $(cat "$HOME/.local/state/noir/glass") == off ]]
if grep -q '^reload$' "$HOME/hyprctl.log"; then exit 1; fi
MOCK_CRT_LOADED=0 "$control" glass 2>/dev/null
[[ $(cat "$HOME/.local/state/noir/glass") == off ]]
"$control" menu
echo 'grace off' > "$state"
if STATUS=1 "$control" lock; then exit 1; fi
"$control" toggle
[[ $(cat "$state") == noir ]]
grep -q '^eval .*e8e8e5ff' "$HOME/hyprctl.log"
grep -qx 'noir-crt refresh' "$HOME/hyprctl.log"
if grep -qE 'reload|monitor|plugin load' "$HOME/hyprctl.log"; then exit 1; fi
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
# Exercise the actual retry loop without sending fixture messages to journald.
log_session() { printf '%s\n' "$1" >&2; }
(sleep 0.45; echo connected > "$sys/card10-HDMI-A-1/status") &
writer=$!
order=$(wait_gpu_order "$sys" "$dev" 2>"$HOME/delayed.log")
wait "$writer"
[[ $order == "$dev/card10:$dev/card1" ]]
grep -q 'card10-HDMI-A-1 connected' "$HOME/delayed.log"

# Run timeout cases concurrently. A stale inherited order must never survive.
check_fallback() {
    local root=$1 expected=$2 result start=$SECONDS
    result=$(wait_gpu_order "$root/drm" "$root/dev" 2>"$root/log")
    [[ -z $result && $((SECONDS - start)) -ge 4 && $((SECONDS - start)) -le 6 ]]
    grep -qF "$expected" "$root/log"
    [[ $(export AQ_DRM_DEVICES=old; launch_session "$result" bash -c 'echo "${AQ_DRM_DEVICES-auto}"') == auto ]]
}
for fixture in laptop missing-amd missing-nvidia; do
    mkdir "$HOME/$fixture"
    cp -r "$sys" "$dev" "$HOME/$fixture/"
done
echo disconnected > "$HOME/laptop/drm/card10-HDMI-A-1/status"
unlink "$HOME/missing-amd/dev/card1"
unlink "$HOME/missing-nvidia/dev/card10"
check_fallback "$HOME/laptop" 'no connected HDMI' &
laptop=$!
check_fallback "$HOME/missing-amd" 'AMD DRM card unavailable' &
noamd=$!
check_fallback "$HOME/missing-nvidia" 'NVIDIA DRM card unavailable' &
nonv=$!
wait "$laptop"
wait "$noamd"
wait "$nonv"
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
