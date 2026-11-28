import QtQuick
import "../config"

Row {
    id: root

    property string timeString: "00:00"
    property int cellSize: 40
    property int cellGap: 0
    property int digitSpacing: 20
    property int colonExtraGap: 52
    property color blockColor: "#DCE8E8E5"

    spacing: root.digitSpacing

    readonly property var glyphs: ({
        "0": ["111", "101", "101", "101", "111"],
        "1": ["010", "110", "010", "010", "111"],
        "2": ["111", "001", "111", "100", "111"],
        "3": ["111", "001", "111", "001", "111"],
        "4": ["101", "101", "111", "001", "001"],
        "5": ["111", "100", "111", "001", "111"],
        "6": ["111", "100", "111", "101", "111"],
        "7": ["111", "001", "001", "001", "001"],
        "8": ["111", "101", "111", "101", "111"],
        "9": ["111", "101", "111", "001", "111"],
        ":": ["0",   "1",   "0",   "1",   "0"]
    })

    Repeater {
        model: root.timeString.length

        Item {
            required property int index
            readonly property string ch: root.timeString.charAt(index)
            readonly property bool isColon: ch === ":"
            readonly property var rows: root.glyphs[ch] || root.glyphs["0"]
            readonly property int cols: rows[0].length

            width: (cols * root.cellSize + (cols - 1) * root.cellGap) + (isColon ? root.colonExtraGap * 2 : 0)
            height: 5 * root.cellSize + 4 * root.cellGap

            Item {
                anchors.centerIn: parent
                width: cols * root.cellSize + (cols - 1) * root.cellGap
                height: parent.height

                Repeater {
                    model: 5 * cols

                    Rectangle {
                        required property int index
                        readonly property int r: Math.floor(index / cols)
                        readonly property int c: index % cols
                        readonly property bool filled: rows[r].charAt(c) === "1"

                        x: c * (root.cellSize + root.cellGap)
                        y: r * (root.cellSize + root.cellGap)
                        width: root.cellSize
                        height: root.cellSize
                        radius: Theme.radiusSharp
                        color: root.blockColor
                        visible: filled
                    }
                }
            }
        }
    }
}
