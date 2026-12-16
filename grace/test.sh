#!/usr/bin/env bash
set -euo pipefail
export HOME=$(mktemp -d)
trap 'rm -rf "$HOME"' EXIT
ln -s "$(cd "$(dirname "$0")/.." && pwd)" "$HOME/NOIR"
export PATH="$HOME:$PATH"
for name in pidof systemctl hyprctl kitty wofi systemd-run hyprlock; do
    cat >"$HOME/$name" <<'MOCK'
#!/usr/bin/env bash
case ${0##*/} in
pidof) exit 1 ;;
systemd-run) echo "${!#}" >> "$HOME/log" ;;
hyprlock) echo "${MESSAGE-Unlocked, exiting!}"; exit "${STATUS-0}" ;;
esac
MOCK
    chmod +x "$HOME/$name"
done
control="$HOME/NOIR/grace/control"
"$control" lock
"$control" toggle
"$control" terminal
"$control" menu
if MESSAGE=cancelled "$control" lock; then exit 1; fi
if STATUS=1 "$control" lock; then exit 1; fi
[[ ! -e $HOME/log ]]
"$control" lock
grep -q margit.wav "$HOME/log"
"$control" mute
"$control" lock
"$control" toggle
"$control" toggle
"$control" lock
[[ $(wc -l < "$HOME/log") == 1 ]]
"$control" mute
"$control" lock
grep -q maliketh.wav "$HOME/log"
"$control" toggle
"$control" lock
[[ $(wc -l < "$HOME/log") == 2 ]]
echo 'GRACE unlock checks passed'
