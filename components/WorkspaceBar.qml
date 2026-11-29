import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtQuick.Layouts
import "../config"

PanelWindow {
    id: wsWindow

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "noir-workspaces"

    anchors.top: true
    anchors.left: true
    margins.top: 8
    margins.left: 12
    exclusiveZone: 0

    implicitWidth: 184
    implicitHeight: 32
    color: "transparent"

    NoirSurface {
        anchors.fill: parent

        RowLayout {
            anchors.fill: parent
            anchors.margins: 4
            spacing: 4

            Repeater {
                model: 5

                Item {
                    required property int index
                    readonly property int wsId: index + 1
                    readonly property bool isActive: Hyprland.focusedWorkspace
                        ? Hyprland.focusedWorkspace.id === wsId
                        : (wsId === 1)
                    readonly property bool hasWindows: {
                        const list = Hyprland.workspaces.values;
                        for (let i = 0; i < list.length; i++) {
                            if (list[i].id === wsId) return true;
                        }
                        return false;
                    }

                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radiusSharp
                        color: isActive
                            ? Theme.ivory
                            : (wsMouse.containsMouse ? Theme.graphite : "transparent")
                        border.width: (!isActive && wsMouse.containsMouse) ? 1 : 0
                        border.color: Theme.charcoal

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        NoirText {
                            anchors.centerIn: parent
                            text: wsId
                            variant: "mono"
                            font.pixelSize: 11
                            color: isActive
                                ? Theme.obsidian
                                : (hasWindows ? Theme.ivory : Theme.midGrey)
                        }
                    }

                    MouseArea {
                        id: wsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Quickshell.execDetached({
                            command: ["hyprctl", "dispatch", "hl.dsp.focus({ workspace = " + wsId + " })"]
                        })
                    }
                }
            }
        }
    }
}
