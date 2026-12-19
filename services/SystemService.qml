pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: root

    // Displayed properties (updated only when visible values change, batched per poll)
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

    // CLOCK_MONOTONIC sample timestamp (seconds) and batch sequence.
    // sampleSeq increments once per completed fast telemetry batch after all display values update.
    property real sampleTs: 0
    property int sampleSeq: 0

    // Exact latest underlying measurements (preserved without extra display notifications).
    property real _rawRamUsedGiB: 0.0
    property real _rawRamTotalGiB: 16.0
    property real _rawRamRatio: 0.0
    property real _rawDiskRatio: 0.0
    property real _rawNetDownBps: 0
    property real _rawNetUpBps: 0

    property real _prevCpuTotal: 0
    property real _prevCpuIdle: 0
    property real _prevRx: -1
    property real _prevTx: -1
    property real _prevNetTs: -1

    property var _pendingFast: ({})
    property var _pendingDisk: null

    function formatSpeed(bps) {
        if (bps >= 1048576) return (bps / 1048576.0).toFixed(1) + " MB/s";
        return Math.round(bps / 1024.0) + " KB/s";
    }

    function _commitFastBatch() {
        const b = root._pendingFast;
        root._pendingFast = ({});

        let hasAny = false;

        if (b.cpu !== undefined) {
            hasAny = true;
            if (b.cpu !== root.cpuPercent)
                root.cpuPercent = b.cpu;
        }

        if (b.ram !== undefined) {
            hasAny = true;
            root._rawRamTotalGiB = b.ram.totalGiB;
            root._rawRamUsedGiB  = b.ram.usedGiB;
            root._rawRamRatio    = b.ram.ratio;
            const totalDisp = Math.round(b.ram.totalGiB * 10) / 10;
            const usedDisp  = Math.round(b.ram.usedGiB * 10) / 10;
            const ratioDisp = Math.round(b.ram.ratio * 200) / 200;
            if (totalDisp !== root.ramTotalGiB)
                root.ramTotalGiB = totalDisp;
            if (usedDisp !== root.ramUsedGiB)
                root.ramUsedGiB = usedDisp;
            if (ratioDisp !== root.ramRatio)
                root.ramRatio = ratioDisp;
        }

        if (b.net !== undefined) {
            hasAny = true;
            root._rawNetDownBps = b.net.downBps;
            root._rawNetUpBps   = b.net.upBps;
            const downText = root.formatSpeed(b.net.downBps);
            const upText   = root.formatSpeed(b.net.upBps);
            const downActiveChanged = (b.net.downBps > 10240) !== (root.netDownBps > 10240);
            const upActiveChanged   = (b.net.upBps > 10240) !== (root.netUpBps > 10240);
            if (downText !== root.netDownText || downActiveChanged) {
                root.netDownBps = b.net.downBps;
                if (downText !== root.netDownText)
                    root.netDownText = downText;
            }
            if (upText !== root.netUpText || upActiveChanged) {
                root.netUpBps = b.net.upBps;
                if (upText !== root.netUpText)
                    root.netUpText = upText;
            }
        }

        if (b.gpu !== undefined) {
            hasAny = true;
            if (b.gpu.available !== root.gpuAvailable)
                root.gpuAvailable = b.gpu.available;
            if (b.gpu.percent !== root.gpuPercent)
                root.gpuPercent = b.gpu.percent;
            if (b.gpu.temp !== root.gpuTemp)
                root.gpuTemp = b.gpu.temp;
        }

        if (hasAny) {
            if (b.ts !== undefined && b.ts > 0)
                root.sampleTs = b.ts;
            root.sampleSeq = root.sampleSeq + 1;
        }
    }

    function _commitDiskBatch() {
        const d = root._pendingDisk;
        root._pendingDisk = null;
        if (!d)
            return;
        root._rawDiskRatio = d.ratio;
        const ratioDisp = Math.round(d.ratio * 200) / 200;
        if (d.usedGiB !== root.diskUsedGiB)
            root.diskUsedGiB = d.usedGiB;
        if (d.totalGiB !== root.diskTotalGiB)
            root.diskTotalGiB = d.totalGiB;
        if (ratioDisp !== root.diskRatio)
            root.diskRatio = ratioDisp;
    }

    property Process fastStatsProc: Process {
        command: ["sh", "-c",
            // Stamp each counter snapshot with CLOCK_MONOTONIC. The next rate
            // calculation therefore uses the measured interval, even after a skipped poll.
            "python3 -c 'import time; print(\"TS:%.9f\" % time.monotonic())'; " +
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
            // Sample at 0, 1 and 2 seconds; exit immediately after the 3rd sample.
            "LC_ALL=C timeout 4s stdbuf -oL nvidia-smi --id=0 --loop=1 --query-gpu=utilization.gpu,temperature.gpu --format=csv,noheader,nounits 2>/dev/null | " +
            "awk -F, '$1 ~ /^[ ]*[0-9]+[ ]*$/ {sum+=$1; n++; t=$2+0; if(n==3) {print \"GPU:\" int(sum/n+0.5), t; exit}} END {if(n<3) print \"GPU:NA\"}'"
        ]
        running: true

        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("TS:")) {
                    const ts = parseFloat(line.slice(3).trim());
                    if (isFinite(ts) && ts > 0)
                        root._pendingFast.ts = ts;
                } else if (line.startsWith("CPU:")) {
                    const p = line.slice(4).trim().split(/\s+/);
                    const total = parseFloat(p[0]) || 0;
                    const idle  = parseFloat(p[1]) || 0;
                    if (root._prevCpuTotal > 0 && total > root._prevCpuTotal) {
                        const dt = total - root._prevCpuTotal;
                        const di = idle  - root._prevCpuIdle;
                        root._pendingFast.cpu = Math.max(0, Math.min(100, Math.round((1.0 - di / dt) * 100)));
                    }
                    root._prevCpuTotal = total;
                    root._prevCpuIdle  = idle;
                } else if (line.startsWith("RAM:")) {
                    const p = line.slice(4).trim().split(/\s+/);
                    const totalKb = parseFloat(p[0]) || 1;
                    const availKb = parseFloat(p[1]) || 0;
                    const usedKb  = Math.max(0, totalKb - availKb);
                    root._pendingFast.ram = {
                        totalGiB: totalKb / (1024 * 1024),
                        usedGiB:  usedKb  / (1024 * 1024),
                        ratio:    Math.max(0, Math.min(1, usedKb / totalKb))
                    };
                } else if (line.startsWith("NET:")) {
                    const p = line.slice(4).trim().split(/\s+/);
                    const rx = parseFloat(p[0]) || 0;
                    const tx = parseFloat(p[1]) || 0;
                    const ts = root._pendingFast.ts !== undefined ? root._pendingFast.ts : -1;
                    if (root._prevRx >= 0 && root._prevNetTs > 0 && ts > root._prevNetTs && rx >= root._prevRx && tx >= root._prevTx) {
                        const dt = ts - root._prevNetTs;
                        if (dt > 0.1) {
                            root._pendingFast.net = {
                                downBps: (rx - root._prevRx) / dt,
                                upBps:   (tx - root._prevTx) / dt
                            };
                        }
                    }
                    root._prevRx = rx;
                    root._prevTx = tx;
                    if (ts > 0)
                        root._prevNetTs = ts;
                } else if (line.startsWith("GPU:")) {
                    const p = line.slice(4).trim().split(/\s+/);
                    root._pendingFast.gpu = {
                        available: p[0] !== "NA",
                        percent:   Math.max(0, Math.min(100, parseInt(p[0], 10) || 0)),
                        temp:      parseInt(p[1], 10) || 0
                    };
                }
            }
        }

        onExited: root._commitFastBatch()
    }

    // nvidia-smi takes ~3.05 s for 3 samples; poll cleanly every 6 s so ticks never
    // overlap or get skipped, keeping idle commit and damage rates low.
    property Timer fastTimer: Timer {
        interval: 6000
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
                root._pendingDisk = {
                    usedGiB:  Math.round(used  / (1024 * 1024 * 1024)),
                    totalGiB: Math.round(total / (1024 * 1024 * 1024)),
                    ratio:    Math.max(0, Math.min(1, used / total))
                };
            }
        }

        onExited: root._commitDiskBatch()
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
