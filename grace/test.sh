#!/usr/bin/env bash
set -euo pipefail
export HOME=$(mktemp -d)
trap 'rm -rf "$HOME"' EXIT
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
"$control" menu
echo 'grace off' > "$state"
if STATUS=1 "$control" lock; then exit 1; fi
"$control" toggle
[[ $(cat "$state") == noir ]]
"$control" lock
printf '\n-c %s\n-c %s\n\n' "$HOME/NOIR/grace/lock.conf" "$HOME/NOIR/grace/lock.conf" | diff - "$HOME/locks"
echo 'Theme and lock checks passed'
