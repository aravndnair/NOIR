"""One-shot helper for the shared NOIR/GRACE application quit binding."""
import json
import os
from pathlib import Path
import re
import subprocess as sp
import sys
import time

STEAM = Path.home() / ".steam/root"
MPRIS = "org.mpris.MediaPlayer2"


def query(*args):
    return sp.check_output(args, text=True, timeout=4).strip()


def require(condition, message):
    if not condition:
        raise ValueError(message)


def check_logs(directory):
    # Steam logs are advisory. Reject recent activity even if it looks complete.
    games, cloud, states = set(), {}, {}
    for name in ("gameprocess", "content", "cloud"):
        path = directory / (name + "_log.txt")
        require(time.time() - path.stat().st_mtime > 90,
                "Recent Steam activity. Wait at least 90 seconds and check Steam.")
        lines = path.read_text(errors="replace").splitlines()
        require(any("AppID" in line for line in lines), "Steam activity history unavailable.")
        for line in lines:
            if name == "gameprocess":
                if m := re.search(r"AppID (\d+) adding PID", line):
                    games.add(m[1])
                if m := re.search(r"Remove (\d+) from running list", line):
                    games.discard(m[1])
            elif name == "content":
                if m := re.search(r"AppID (\d+) state changed : (.*)", line):
                    states[m[1]] = m[2].strip(", ")
            elif name == "cloud" and (m := re.search(r"\[AppID (\d+)\] (.*)", line)):
                app, event = m.groups()
                if event.startswith("Starting sync"):
                    cloud[app] = event
                elif event.startswith(("Successfully synced", "Eval complete",
                                       "GetAppQuotaUsage - Success", "AutoCloud is disabled",
                                       "Upload complete, result OK")):
                    cloud.pop(app, None)
                elif event.startswith("Init cache request complete") and cloud.get(app) == "Starting sync (init,)":
                    cloud.pop(app)
                elif "beginning" in event or "conflict" in event.lower() or "failed" in event.lower():
                    cloud[app] = event
    require(states and all(v in ("Fully Installed", "Uninstalled") for v in states.values()),
            "Steam content may be busy.")
    require(not games, "Steam may still be tracking a game.")
    require(not cloud, "Steam Cloud sync may be incomplete.")


def check_libraries(root):
    config = (root / "steamapps/libraryfolders.vdf").read_text()
    libraries = re.findall(r'"path"\s+"([^"]+)"', config)
    require(libraries and len(libraries) == config.count('"path"'), "Unknown Steam libraries.")
    for library in libraries:
        apps = Path(library) / "steamapps"
        require(apps.is_dir(), "Steam library unavailable.")
        children = list(apps.iterdir())
        for folder in (apps / "downloading", apps / "workshop/downloads"):
            if folder.exists():
                require(not any(folder.iterdir()), "Steam has pending downloads.")
        manifests = [p for p in children if p.match("appmanifest_*.acf")]
        require(manifests, "No installed game manifests in Steam library.")
        for path in manifests:
            values = dict(re.findall(r'"(\w+)"\s+"(\d+)"', path.read_text()))
            require(values.get("StateFlags") == "4", "Steam game or update may be active.")
            for total, done in (("BytesToDownload", "BytesDownloaded"), ("BytesToStage", "BytesStaged")):
                require(total in values and values[total] == values.get(done),
                        "Steam download or staging status is incomplete.")


def check_steam():
    require(query("systemctl", "--user", "show", "noir-evrima.service",
                  "-p", "ActiveState", "--value") == "inactive", "Evrima guard may be active.")
    for window in json.loads(query("hyprctl", "clients", "-j")):
        app = window["class"].lower()
        require(not app.startswith("steam_app_") and app != "theisleclient-win64-shipping.exe",
                "A game window is open.")
    for proc in Path("/proc").iterdir():
        if not proc.name.isdigit():
            continue
        try:
            if proc.stat().st_uid != os.getuid():
                continue
            env = (proc / "environ").read_bytes()
        except (FileNotFoundError, ProcessLookupError, PermissionError):
            continue  # Some sandboxed helpers do not expose their environment.
        require(not re.search(rb"(?:^|\0)Steam(?:App|Game)Id=[1-9]", env),
                "A Steam game or game helper is running.")
    check_libraries(STEAM)
    check_logs(STEAM / "logs")


def steam_process(pid, *, allow_helper=False):
    # The browser helper can outlive the client, and steam.pid can be stale.
    # Only absence of the process is benign. Missing installation files matter.
    try:
        running = Path(f"/proc/{pid}/exe").stat()
    except (FileNotFoundError, ProcessLookupError):
        return False
    names = ("steam", "steamwebhelper") if allow_helper else ("steam",)
    require(any(os.path.samestat(running, (STEAM / "steamrt64" / name).stat())
                for name in names), "Cannot verify Steam process.")
    return True


def quit_steam(still_closed=None):
    pidfile = STEAM.parent / "steam.pid"
    client = int(pidfile.read_text())
    if not steam_process(client):
        return
    check_steam()
    answer = sp.run(["zenity", "--question", "--default-cancel", "--timeout=30",
                     "--title=Quit Steam?", "--ok-label=Quit Steam",
                     "--text=Check Steam first. Are all games closed, downloads finished "
                            "and Steam Cloud saves up to date? If unsure, cancel."])
    if answer.returncode == 0:
        check_steam()
        if still_closed is not None and not still_closed():
            return
        if steam_process(client):
            require(int(pidfile.read_text()) == client, "Steam client changed.")
            sp.run(["steam", "-shutdown"], check=True)


def close_window(pid, address):
    # Check and close in one compositor callback, never a newly focused app.
    query("hyprctl", "eval", f'local w=hl.get_active_window() '
          f'if w and w.pid=={pid} and w.address=="{address}" then '
          'hl.dispatch(hl.dsp.window.close()) end')


def is_game(window, proc):
    classes = (window["class"].lower(), window.get("initialClass", "").lower())
    if str(window.get("contentType", "")).lower() == "game" or any(
        c.startswith(("steam_app_", "theisleclient")) or c == "theisle.exe" for c in classes
    ):
        return True
    try:
        env = (proc / "environ").read_bytes()
    except OSError:
        return False
    return bool(re.search(rb"(?:^|\0)Steam(?:App|Game)Id=[1-9]", env))


def quit_spotify(pid, address):
    # Do not activate a stopped player. Bind both calls to the same unique owner.
    bus = ["busctl", "--user", "--auto-start=no"]
    try:
        owner = json.loads(query(*bus, "call", "org.freedesktop.DBus", "/org/freedesktop/DBus",
                                 "org.freedesktop.DBus", "GetNameOwner", "s", MPRIS + ".spotify")[2:])
        target = [owner, "/org/mpris/MediaPlayer2", MPRIS]
        can_quit = query(*bus, "get-property", *target, "CanQuit") == "b true"
    except (sp.SubprocessError, ValueError):
        can_quit = False
    if can_quit:
        sp.run([*bus, "call", *target, "Quit"], check=True)
    else:
        close_window(pid, address)


# Only the original running instance may receive a last-window quit request.
# Flatpak's D-Bus proxy has a different PID but shares the app's systemd scope.
BUS = ["busctl", "--user", "--auto-start=no", "--json=short"]
DBUS = ["call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus"]
TELEGRAM = ("org.telegram.desktop", "telegramdesktop", "telegram-desktop")
SPOTIFY = ("spotify", "com.spotify.client")


def bus_value(*args):
    return json.loads(query(*BUS, *args))["data"]


def same_instance(proc, owner):
    pid = bus_value(*DBUS, "GetConnectionUnixProcessID", "s", owner)[0]
    return (proc / "cgroup").read_text() == Path(f"/proc/{pid}/cgroup").read_text()


def telegram_quit_action(proc):
    items = bus_value("get-property", "org.kde.StatusNotifierWatcher",
                      "/StatusNotifierWatcher", "org.kde.StatusNotifierWatcher",
                      "RegisteredStatusNotifierItems")
    for item in items:
        owner, _, path = item.partition("/")
        if not owner.startswith(":") or not same_instance(proc, owner):
            continue
        menu_path = bus_value("get-property", owner, "/" + path, "org.kde.StatusNotifierItem", "Menu")
        menu = ["call", owner, menu_path, "com.canonical.dbusmenu"]
        entries = bus_value(*menu, "GetLayout", "iias", "0", "1", "1", "label")[1][2]
        for entry in entries:
            number, props, _ = entry["data"]
            if props.get("label", {}).get("data") == "Quit Telegram":
                return [*BUS, *menu, "Event", "isvu", str(number), "clicked", "i", "0", "0"]
    raise ValueError("Telegram is still running. Its Quit Telegram menu action was unavailable.")


def after_close(pid, app):
    proc = Path(f"/proc/{pid}")
    classes = {"telegram": TELEGRAM, "spotify": SPOTIFY, "steam": ("steam",)}[app]

    def still_closed():
        windows = json.loads(query("hyprctl", "clients", "-j"))
        return proc.exists() and not any(
            w["pid"] == pid or w["class"].lower() in classes
            or w.get("initialClass", "").lower() in classes for w in windows)

    # Allow native exit, window replacement and tray transitions to finish.
    time.sleep(1.5)
    if not still_closed():
        return
    if app == "steam":
        if steam_process(pid, allow_helper=True):
            quit_steam(still_closed)
        return
    flatpak = "org.telegram.desktop" if app == "telegram" else "com.spotify.Client"
    if f"name={flatpak}" not in (proc / "root/.flatpak-info").read_text().splitlines():
        return
    if app == "telegram":
        command = telegram_quit_action(proc)
    else:
        owner = bus_value(*DBUS, "GetNameOwner", "s", MPRIS + ".spotify")[0]
        target = [owner, "/org/mpris/MediaPlayer2", MPRIS]
        if not same_instance(proc, owner) or not bus_value("get-property", *target, "CanQuit"):
            return
        command = [*BUS, "call", *target, "Quit"]
    if still_closed():
        sp.run(command, check=True)


def main(pid, address):
    require(re.fullmatch(r"0x[0-9a-fA-F]+", address), "Invalid window address.")
    w = json.loads(query("hyprctl", "activewindow", "-j"))
    if w.get("pid") != pid or w.get("address") != address:
        return
    app = w["class"].lower()
    proc = Path(f"/proc/{pid}")
    if app == "steam":
        if steam_process(pid, allow_helper=True):
            quit_steam()
    elif app in TELEGRAM:
        require("name=org.telegram.desktop" in (proc / "root/.flatpak-info").read_text().splitlines(),
                "Unverified Telegram instance.")
        sp.run(["flatpak", "run", "--command=Telegram", "org.telegram.desktop", "-quit"], check=True)
    elif app in SPOTIFY:
        require((proc / "comm").read_text().strip().lower() == "spotify", "Unverified Spotify window.")
        quit_spotify(pid, address)
    elif is_game(w, proc):
        answer = sp.run(["zenity", "--question", "--default-cancel", "--timeout=30",
                         "--title=Quit game?", "--ok-label=Quit game",
                         "--text=Ask this game to close? Unsaved progress may be lost."])
        if answer.returncode == 0:
            close_window(pid, address)
    else:
        # Discord's main window calls app.quit() with MINIMIZE_TO_TRAY=false.
        close_window(pid, address)


if __name__ == "__main__":
    try:
        if sys.argv[1] == "--closed":
            after_close(int(sys.argv[2]), sys.argv[3])
        else:
            main(int(sys.argv[1]), sys.argv[2])
    except (OSError, sp.SubprocessError, ValueError, KeyError) as error:
        sp.run(["notify-send", "Quit request stopped", str(error)])
