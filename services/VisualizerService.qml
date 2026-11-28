pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: root

    property var bars: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    property bool active: false

    readonly property bool shouldRun: MediaService.isPlaying

    onShouldRunChanged: {
        if (!shouldRun) {
            root.active = false;
            root.bars = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        }
    }

    property Process cavaProcess: Process {
        command: ["sh", "-c", "exec cava -p \"$HOME/NOIR/config/cava.conf\""]
        running: root.shouldRun

        stdout: SplitParser {
            onRead: data => {
                const parts = data.trim().split(";");
                let anySound = false;
                const next = [];
                for (let i = 0; i < 16; i++) {
                    const val = i < parts.length ? (parseInt(parts[i], 10) || 0) : 0;
                    const clamped = Math.max(0, Math.min(100, val));
                    if (clamped > 2) anySound = true;
                    next.push(clamped);
                }
                if (!anySound && !root.active) return;
                root.bars = next;
                root.active = anySound;
            }
        }
    }
}
