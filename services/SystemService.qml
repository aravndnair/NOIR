pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: root

    property int cpuPercent: 0
    property real ramUsedGiB: 0.0
    property real ramTotalGiB: 16.0
    property real ramRatio: 0.0
    property bool gpuAvailable: false
    property int gpuPercent: 0
    property int gpuTemp: 0
    property int diskUsedGiB: 0
    property int diskTotalGiB: 477
    property real diskRatio: 0.0

    property real netDownBps: 0
    property real netUpBps: 0
    property string netDownText: "0 KB/s"
    property string netUpText: "0 KB/s"

    property real _prevCpuTotal: 0
    property real _prevCpuIdle: 0
    property real _prevRx: -1
    property real _prevTx: -1

    function formatSpeed(bps) {
        if (bps >= 1048576) return (bps / 1048576.0).toFixed(1) + " MB/s";
        return Math.round(bps / 1024.0) + " KB/s";
    }

    property Process fastStatsProc: Process {
        command: ["sh", "-c",
            "awk '/^cpu / {print \"CPU:\" $2+$3+$4+$5+$6+$7+$8 \" \" $5+$6}' /proc/stat; " +
            "awk '/MemTotal:/ {t=$2} /MemAvailable:/ {a=$2} END {print \"RAM:\" t \" \" a}' /proc/meminfo; " +
            "awk '$1 ~ /^wl|^en|^eth/ {rx+=$2; tx+=$10} END {print \"NET:\" rx \" \" tx}' /proc/net/dev; " +
            // Do not wake a runtime-suspended NVIDIA display adapter for telemetry.
            "for gpu in /sys/class/drm/card[0-9]*/device; do " +
            "  [ -r \"$gpu/vendor\" ] || continue; read -r vendor < \"$gpu/vendor\" || continue; " +
            "  [ \"$vendor\" = 0x10de ] || continue; " +
            "  read -r class < \"$gpu/class\" || continue; " +
            "  case $class in 0x03*) ;; *) continue ;; esac; " +
            "  if read -r state < \"$gpu/power/runtime_status\" && [ \"$state\" = suspended ]; then " +
            "    echo 'GPU:0 0'; exit 0; " +
            "  fi; " +
            "done; " +
            // Sample at 0, 1 and 2 seconds. Release the driver between batches.
            "LC_ALL=C timeout 2.6s stdbuf -oL nvidia-smi --id=0 --loop=1 --query-gpu=utilization.gpu,temperature.gpu --format=csv,noheader,nounits 2>/dev/null | " +
            "awk -F, '$1 ~ /^[ ]*[0-9]+[ ]*$/ {sum+=$1; n++; t=$2+0} END {if(n==3) print \"GPU:\" int(sum/n+0.5), t; else print \"GPU:NA\"}'"
        ]
        running: true

        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("CPU:")) {
                    const p = line.slice(4).trim().split(/\s+/);
                    const total = parseFloat(p[0]) || 0;
                    const idle  = parseFloat(p[1]) || 0;
                    if (root._prevCpuTotal > 0 && total > root._prevCpuTotal) {
                        const dt = total - root._prevCpuTotal;
                        const di = idle  - root._prevCpuIdle;
                        root.cpuPercent = Math.max(0, Math.min(100, Math.round((1.0 - di / dt) * 100)));
                    }
                    root._prevCpuTotal = total;
                    root._prevCpuIdle  = idle;
                } else if (line.startsWith("RAM:")) {
                    const p = line.slice(4).trim().split(/\s+/);
                    const totalKb = parseFloat(p[0]) || 1;
                    const availKb = parseFloat(p[1]) || 0;
                    const usedKb  = Math.max(0, totalKb - availKb);
                    root.ramTotalGiB = totalKb / (1024 * 1024);
                    root.ramUsedGiB  = usedKb  / (1024 * 1024);
                    root.ramRatio    = Math.max(0, Math.min(1, usedKb / totalKb));
                } else if (line.startsWith("NET:")) {
                    const p = line.slice(4).trim().split(/\s+/);
                    const rx = parseFloat(p[0]) || 0;
                    const tx = parseFloat(p[1]) || 0;
                    if (root._prevRx >= 0 && rx >= root._prevRx && tx >= root._prevTx) {
                        root.netDownBps = (rx - root._prevRx) / 3.0;
                        root.netUpBps   = (tx - root._prevTx) / 3.0;
                        root.netDownText = root.formatSpeed(root.netDownBps);
                        root.netUpText   = root.formatSpeed(root.netUpBps);
                    }
                    root._prevRx = rx;
                    root._prevTx = tx;
                } else if (line.startsWith("GPU:")) {
                    const p = line.slice(4).trim().split(/\s+/);
                    root.gpuAvailable = p[0] !== "NA";
                    root.gpuPercent = Math.max(0, Math.min(100, parseInt(p[0], 10) || 0));
                    root.gpuTemp    = parseInt(p[1], 10) || 0;
                }
            }
        }
    }

    property Timer fastTimer: Timer {
        interval: 3000
        running: true
        repeat: true
        onTriggered: {
            if (!root.fastStatsProc.running)
                root.fastStatsProc.running = true;
        }
    }

    property Process diskProc: Process {
        command: ["sh", "-c", "df -B1 / | awk 'NR==2 {print $3 \" \" $2}'"]
        running: true

        stdout: SplitParser {
            onRead: line => {
                const p = line.trim().split(/\s+/);
                const used  = parseFloat(p[0]) || 0;
                const total = parseFloat(p[1]) || 1;
                root.diskUsedGiB  = Math.round(used  / (1024 * 1024 * 1024));
                root.diskTotalGiB = Math.round(total / (1024 * 1024 * 1024));
                root.diskRatio    = Math.max(0, Math.min(1, used / total));
            }
        }
    }

    property Timer diskTimer: Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: {
            if (!root.diskProc.running)
                root.diskProc.running = true;
        }
    }
}
