import QtQuick
import "../config"
import "../services"

Row {
    id: root

    property int barCount: 16
    property int barWidth: 3
    property int barSpacing: 3
    property int maxHeight: 24
    property color activeColor: Theme.ivory
    property color idleColor: Theme.charcoal

    spacing: root.barSpacing
    height: root.maxHeight

    Repeater {
        model: root.barCount

        Item {
            required property int index
            width: root.barWidth
            height: root.maxHeight

            readonly property int sampleIndex: Math.min(
                VisualizerService.bars.length - 1,
                Math.floor(index * VisualizerService.bars.length / root.barCount)
            )
            readonly property int level: VisualizerService.bars[sampleIndex] || 0

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                radius: Theme.radiusSharp
                height: Math.max(2, Math.round((parent.level / 100.0) * root.maxHeight))
                color: parent.level > 4 ? root.activeColor : root.idleColor

                Behavior on height {
                    NumberAnimation { duration: 55; easing.type: Easing.OutQuad }
                }

                Behavior on color {
                    ColorAnimation { duration: 120 }
                }
            }
        }
    }
}
