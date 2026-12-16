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
            }

            Repeater {
                // Keep delegates alive when telemetry changes.
                model: 4
                ColumnLayout {
                    required property int index
                    readonly property var metric: {
                        switch (index) {
                        case 0: return { icon: "cpu",  name: "CPU",  value: SystemService.cpuPercent + "%", ratio: SystemService.cpuPercent / 100.0 };
                        case 1: return { icon: "ram",  name: "RAM",  value: SystemService.ramUsedGiB.toFixed(1) + " / " + SystemService.ramTotalGiB.toFixed(1) + " GiB", ratio: SystemService.ramRatio };
                        case 2: return { icon: "gpu",  name: "GPU AVG",  value: !SystemService.gpuAvailable ? "—" : SystemService.gpuPercent + "%", ratio: SystemService.gpuPercent / 100.0 };
                        default: return { icon: "nvme", name: "NVMe", value: SystemService.diskUsedGiB + " / " + SystemService.diskTotalGiB + " GiB", ratio: SystemService.diskRatio };
                        }
                    }
                    Layout.fillWidth: true
                    spacing: 5

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.spaceSm

                        NoirIcon { name: metric.icon; iconColor: Theme.ivory }
                        NoirText { text: metric.name; variant: "label"; highlight: true }
                        Item { Layout.fillWidth: true }
                        NoirText { text: metric.value; variant: "mono"; font.pixelSize: 11 }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 3
                        Rectangle { anchors.fill: parent; color: Theme.charcoal }
                        Rectangle {
                            anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                            color: Theme.ivory
                            width: Math.max(2, Math.round(parent.width * metric.ratio))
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
