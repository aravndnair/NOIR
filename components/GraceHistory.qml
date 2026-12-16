import QtQuick

// Each column stores one three-second sample. Keep newer samples at the right.
Item {
    id: chart
    required property real cpu
    required property real gpu
    property var samples: []
    implicitHeight: 54
    implicitWidth: 240

    Timer {
        interval: 3000
        triggeredOnStart: true
        repeat: true
        running: chart.visible
        onTriggered: {
            chart.samples = chart.samples.slice(-19).concat([{cpu: chart.cpu, gpu: chart.gpu}])
            plot.requestPaint()
        }
    }
    Canvas {
        id: plot
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.fillStyle = "#512f12"
            for (let i = 0; i <= 19; i++)
                ctx.fillRect(Math.round(i * (width - 1) / 19), height - 1, 1, 1)
            for (const key of ["gpu", "cpu"]) {
                ctx.strokeStyle = key === "cpu" ? "#ffe8ac" : "#ff781e"
                ctx.lineWidth = 1.5
                ctx.beginPath()
                for (let j = 0; j < chart.samples.length; j++) {
                    const x = (20 - chart.samples.length + j) * (width - 2) / 19
                    const y = height - 3 - Math.min(100, Math.max(0, chart.samples[j][key])) * (height - 20) / 100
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
