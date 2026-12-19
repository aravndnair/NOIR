import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"
import "../services"

PanelWindow {
    id: sysWindow

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "noir-system-panel"

    anchors.top: true
    anchors.right: true
    margins.top: 64
    margins.right: 28
    exclusiveZone: 0

    implicitWidth: 276
    implicitHeight: Theme.grace ? 540 : 320
    color: "transparent"

    Item {
        id: frame
        anchors.fill: parent

        Rectangle { x: 0; y: 0; width: 18; height: 1; color: Theme.ivory }
        Rectangle { x: 0; y: 0; width: 1; height: parent.height - 28; color: Theme.midGrey }
        Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 18; height: 1; color: Theme.ivory }
        Rectangle { anchors.right: parent.right; anchors.bottom: parent.bottom; width: 1; height: 18; color: Theme.ivory }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 13

            NoirText {
                text: Theme.grace ? "RADAHN // SYSTEM" : "SYSTEM"
                variant: "label"
                highlight: true
                font.pixelSize: 12
                font.letterSpacing: 3.0
            }

            Image {
                visible: Theme.grace
                Layout.fillWidth: true
                Layout.preferredHeight: 140
                source: Theme.grace ? Qt.resolvedUrl("../grace/radahn.png") : ""
                smooth: false
            }
            GraceHistory {
                visible: Theme.grace
                Layout.fillWidth: true
                cpu: SystemService.cpuPercent
                gpu: SystemService.gpuPercent
                sampleTs: SystemService.sampleTs
                sampleSeq: SystemService.sampleSeq
            }

            Repeater {
                // Keep delegates alive when telemetry changes.
                model: 4
                ColumnLayout {
                    required property int index
                    readonly property string metricIcon: index === 0 ? "cpu" : index === 1 ? "ram" : index === 2 ? "gpu" : "nvme"
                    readonly property string metricName: index === 0 ? "CPU" : index === 1 ? "RAM" : index === 2 ? "GPU AVG" : "NVMe"
                    readonly property string metricValue: {
                        switch (index) {
                        case 0: return SystemService.cpuPercent + "%";
                        case 1: return SystemService.ramUsedGiB.toFixed(1) + " / " + SystemService.ramTotalGiB.toFixed(1) + " GiB";
                        case 2: return !SystemService.gpuAvailable ? "—" : SystemService.gpuPercent + "%";
                        default: return SystemService.diskUsedGiB + " / " + SystemService.diskTotalGiB + " GiB";
                        }
                    }
                    readonly property real metricRatio: {
                        switch (index) {
                        case 0: return SystemService.cpuPercent / 100.0;
                        case 1: return SystemService.ramRatio;
                        case 2: return SystemService.gpuPercent / 100.0;
                        default: return SystemService.diskRatio;
                        }
                    }
                    Layout.fillWidth: true
                    spacing: 5

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spaceSm

                        NoirIcon { name: metricIcon; iconColor: Theme.ivory }
                        NoirText { text: metricName; variant: "label"; highlight: true }
                        Item { Layout.fillWidth: true }
                        NoirText { text: metricValue; variant: "mono"; font.pixelSize: 11 }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 3
                        Rectangle { anchors.fill: parent; color: Theme.charcoal }
                        Rectangle {
                            anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                            color: Theme.ivory
                            width: Math.max(2, Math.round(parent.width * metricRatio))
                        }
                    }
                }
            }

            // Live Internet Speed row (Down / Up)
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceSm

                NoirText { text: "NET"; variant: "label"; highlight: true }
                Item { Layout.fillWidth: true }
                NoirText { text: "↓ " + SystemService.netDownText; variant: "mono"; font.pixelSize: 11; highlight: SystemService.netDownBps > 10240 }
                NoirText { text: "↑ " + SystemService.netUpText;   variant: "mono"; font.pixelSize: 11; muted: SystemService.netUpBps <= 10240 }
            }

            Item { Layout.fillHeight: true }

            // Live monochrome audio visualizer
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 38

                AudioBars {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    barCount: 16
                    barWidth: 4
                    barSpacing: 8
                    maxHeight: 34
                    activeColor: Theme.ivory
                    idleColor: Theme.charcoal
                }
            }
        }
    }
}
