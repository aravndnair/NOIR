pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    property bool wifiEnabled: true
    property string wifiSsid: "WI-FI"
    property bool btEnabled: false
    property int batteryPercent: 100
    property bool batteryCharging: false
    property int brightnessPercent: 80
    property bool dndEnabled: false
    property string powerProfile: "balanced"

    property Process statusProc: Process {
        command: ["sh", "-c",
            "echo \"WIFI:$(nmcli radio wifi 2>/dev/null || echo disabled)\"; " +
            "SSID=$(nmcli -t -f TYPE,NAME connection show --active | awk -F: '$1==\"802-11-wireless\"{print $2; exit}'); echo \"SSID:$SSID\"; " +
            "BT=$(bluetoothctl show 2>/dev/null | awk '/Powered:/{print $2; exit}'); echo \"BT:${BT:-no}\"; " +
            "BAT_DIR=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n 1); " +
            "if [ -n \"$BAT_DIR\" ]; then echo \"BAT:$(cat \"$BAT_DIR/capacity\" 2>/dev/null) $(cat \"$BAT_DIR/status\" 2>/dev/null)\"; fi; " +
            "BRI=$(brightnessctl -m 2>/dev/null | awk -F',' '{gsub(/%/,\"\",$4); print $4; exit}'); echo \"BRI:${BRI:-80}\"; " +
            "PWR=$(busctl get-property org.freedesktop.UPower.PowerProfiles /org/freedesktop/UPower/PowerProfiles org.freedesktop.UPower.PowerProfiles ActiveProfile 2>/dev/null | awk '{print $2}' | tr -d '\"'); echo \"PWR:${PWR:-balanced}\""
        ]
        running: true

        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("WIFI:")) {
                    root.wifiEnabled = line.slice(5).trim() === "enabled";
                } else if (line.startsWith("SSID:")) {
                    const s = line.slice(5).trim();
                    root.wifiSsid = s.length > 0 ? s : (root.wifiEnabled ? "ON" : "OFF");
                } else if (line.startsWith("BT:")) {
                    root.btEnabled = line.slice(3).trim() === "yes";
                } else if (line.startsWith("BAT:")) {
                    const p = line.slice(4).trim().split(/\s+/);
                    root.batteryPercent = parseInt(p[0], 10) || 0;
                    root.batteryCharging = (p[1] === "Charging" || p[1] === "Full");
                } else if (line.startsWith("BRI:")) {
                    root.brightnessPercent = Math.max(1, Math.min(100, parseInt(line.slice(4).trim(), 10) || 80));
                } else if (line.startsWith("PWR:")) {
                    root.powerProfile = line.slice(4).trim() || "balanced";
                }
            }
        }
    }

    property Timer pollTimer: Timer {
        interval: 10000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    function refresh() {
        if (!statusProc.running) statusProc.running = true;
    }

    function toggleWifi() {
        const next = !wifiEnabled;
        wifiEnabled = next;
        Quickshell.execDetached({ command: ["nmcli", "radio", "wifi", next ? "on" : "off"] });
    }

    function toggleBluetooth() {
        const next = !btEnabled;
        btEnabled = next;
        Quickshell.execDetached({ command: ["bluetoothctl", "power", next ? "on" : "off"] });
    }

    function toggleDnd() {
        dndEnabled = !dndEnabled;
    }

    function setBrightness(pct) {
        const clamped = Math.max(5, Math.min(100, Math.round(pct)));
        brightnessPercent = clamped;
        Quickshell.execDetached({ command: ["brightnessctl", "set", clamped + "%"] });
    }

    function setVolume(pct) {
        const clamped = Math.max(0, Math.min(100, Math.round(pct)));
        Quickshell.execDetached({ command: ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", (clamped / 100.0).toFixed(2)] });
    }

    function toggleMute() {
        Quickshell.execDetached({ command: ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"] });
    }

    function setPowerProfile(profile) {
        powerProfile = profile;
        Quickshell.execDetached({
            command: [
                "busctl", "set-property",
                "org.freedesktop.UPower.PowerProfiles",
                "/org/freedesktop/UPower/PowerProfiles",
                "org.freedesktop.UPower.PowerProfiles",
                "ActiveProfile", "s", profile
            ]
        });
    }
}
