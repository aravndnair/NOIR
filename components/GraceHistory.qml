import QtQuick

// Plots timestamped samples across the most recent 60 seconds (newest at the right).
Item {
    id: chart
    required property real cpu
    required property real gpu
    // Coordinated batch timestamp (monotonic seconds) and sequence from SystemService.
    // When sampleSeq >= 0, sampling follows telemetry batches instead of an independent timer.
    property real sampleTs: 0
    property int sampleSeq: -1
    readonly property real windowSec: 60.0
    property var samples: []
    property string _lastPaintedSignature: ""
    property int _lastRecordedSeq: -1
    implicitHeight: 54
    implicitWidth: 240

    function _effectivePts(w) {
        const n = chart.samples.length
        if (n === 0 || w <= 0)
            return []
        const latestTs = chart.samples[n - 1].ts
        const cutoff = latestTs - chart.windowSec
        const spanW = Math.max(1, w - 2)
        const pts = []
        let firstVisible = 0
        while (firstVisible < n && chart.samples[firstVisible].ts < cutoff)
            firstVisible++

        // Clip the leading segment at the exact 60-second boundary. This keeps an
        // old anchor from being pinned to the left edge when polling pauses.
        if (firstVisible > 0 && firstVisible < n) {
            const before = chart.samples[firstVisible - 1]
            const after = chart.samples[firstVisible]
            const dt = after.ts - before.ts
            const f = dt > 0 ? Math.max(0, Math.min(1, (cutoff - before.ts) / dt)) : 1
            pts.push({
                x: 0,
                cpu: before.cpu + (after.cpu - before.cpu) * f,
                gpu: before.gpu + (after.gpu - before.gpu) * f
            })
        }
        for (let i = firstVisible; i < n; i++) {
            const s = chart.samples[i]
            const x = Math.max(0, Math.min(spanW, ((s.ts - cutoff) / chart.windowSec) * spanW))
            pts.push({ x: x, cpu: s.cpu, gpu: s.gpu })
        }
        return pts
    }

    function _collapseSeries(pts, key) {
        const out = []
        for (let i = 0; i < pts.length; i++) {
            const p = pts[i]
            const rx = Math.round(p.x * 2) / 2
            const rv = Math.min(100, Math.max(0, p[key]))
            if (out.length >= 2 && out[out.length - 1].v === rv && out[out.length - 2].v === rv) {
                out[out.length - 1].x = rx
            } else {
                out.push({ x: rx, v: rv })
            }
        }
        return out
    }

    function renderedSignature() {
        const w = Math.round(width)
        const h = Math.round(height)
        if (w <= 0 || h <= 0)
            return ""
        const pts = _effectivePts(w)
        if (pts.length === 0)
            return w + "x" + h + ":empty"
        const gpuS = _collapseSeries(pts, "gpu")
        const cpuS = _collapseSeries(pts, "cpu")
        let sig = w + "x" + h
        sig += "|G:" + gpuS.map(p => p.x + "," + p.v).join(";")
        sig += "|C:" + cpuS.map(p => p.x + "," + p.v).join(";")
        return sig
    }

    function requestPaintIfNeeded() {
        if (!chart.visible || !plot.available)
            return
        const sig = renderedSignature()
        if (!sig || sig === chart._lastPaintedSignature)
            return
        plot.requestPaint()
    }

    function recordSample(cpuValue, gpuValue, tsValue) {
        const ts = (tsValue !== undefined && tsValue > 0) ? tsValue : (Date.now() / 1000.0)
        const nextSample = {
            ts: ts,
            cpu: Math.min(100, Math.max(0, cpuValue)),
            gpu: Math.min(100, Math.max(0, gpuValue))
        }
        const previousTs = chart.samples.length > 0 ? chart.samples[chart.samples.length - 1].ts : -1
        const base = (previousTs > 0 && (ts < previousTs || ts - previousTs > chart.windowSec))
            ? []
            : chart.samples
        const combined = base.concat([nextSample])
        const cutoff = ts - chart.windowSec
        // Retain samples within [cutoff, ts] plus at most one anchor sample just before cutoff
        // so the curve meets the left edge smoothly without jumping.
        let keepFrom = 0
        for (let i = 0; i < combined.length; i++) {
            if (combined[i].ts >= cutoff) {
                keepFrom = Math.max(0, i - 1)
                break
            }
            keepFrom = i
        }
        chart.samples = combined.slice(keepFrom)
        chart.requestPaintIfNeeded()
    }

    onSampleSeqChanged: {
        if (chart.sampleSeq < 0 || chart.sampleSeq === chart._lastRecordedSeq)
            return
        chart._lastRecordedSeq = chart.sampleSeq
        chart.recordSample(chart.cpu, chart.gpu, chart.sampleTs)
    }

    onVisibleChanged: {
        if (chart.visible)
            chart.requestPaintIfNeeded()
    }

    onWidthChanged: chart.requestPaintIfNeeded()
    onHeightChanged: chart.requestPaintIfNeeded()

    Component.onCompleted: {
        if (chart.sampleSeq > 0) {
            chart._lastRecordedSeq = chart.sampleSeq
            chart.recordSample(chart.cpu, chart.gpu, chart.sampleTs)
        }
    }

    // Standalone fallback timer when sampleSeq is not bound (sampleSeq < 0).
    Timer {
        interval: 6000
        triggeredOnStart: true
        repeat: true
        running: chart.sampleSeq < 0 && chart.visible
        onTriggered: chart.recordSample(chart.cpu, chart.gpu, Date.now() / 1000.0)
    }

    Canvas {
        id: plot
        anchors.fill: parent
        renderStrategy: Canvas.Immediate
        onAvailableChanged: {
            if (plot.available && chart.visible)
                chart.requestPaintIfNeeded()
        }
        onPaint: {
            chart._lastPaintedSignature = chart.renderedSignature()
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.fillStyle = "#512f12"
            for (let i = 0; i <= 19; i++)
                ctx.fillRect(Math.round(i * (width - 1) / 19), height - 1, 1, 1)
            const pts = chart._effectivePts(width)
            for (const key of ["gpu", "cpu"]) {
                ctx.strokeStyle = key === "cpu" ? "#ffe8ac" : "#ff781e"
                ctx.lineWidth = 1.5
                ctx.beginPath()
                for (let j = 0; j < pts.length; j++) {
                    const x = pts[j].x
                    const y = height - 3 - Math.min(100, Math.max(0, pts[j][key])) * (height - 20) / 100
                    if (j === 0) ctx.moveTo(x, y)
                    else ctx.lineTo(x, y)
                }
                ctx.stroke()
            }
        }
    }
    Text {
        text: '<font color="#ffe8ac">CPU</font>  <font color="#ff781e">GPU</font>'
        textFormat: Text.RichText
        font.family: "Noto Sans Mono"
        font.pixelSize: 10
    }
    Text {
        anchors.right: parent.right
        text: "60 S"
        color: "#cd924d"
        font.family: "Noto Sans Mono"
        font.pixelSize: 10
    }
}
