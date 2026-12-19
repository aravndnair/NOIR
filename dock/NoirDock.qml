import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"

PanelWindow {
    id: dockWindow

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "noir-dock"

    property string orientation: "left"
    readonly property bool isVertical: orientation === "left"

    anchors.left: isVertical
    anchors.bottom: !isVertical
    margins.left: isVertical ? 12 : 0
    margins.bottom: !isVertical ? 12 : 0
    exclusiveZone: 0

    implicitWidth: isVertical ? 210 : 320
    implicitHeight: isVertical ? 320 : 100
    color: "transparent"

    mask: Region {
        item: dockFrame
    }

    property int hoveredIndex: -1

    readonly property var apps: [
        { label: "TERMINAL", icon: "terminal", cmd: ["kitty"] },
        { label: "BROWSER",  icon: "browser",  cmd: ["firefox"] },
        { label: "FILES",    icon: "files",    cmd: ["dolphin"] },
        { label: "MUSIC",    icon: "music",    cmd: ["flatpak", "run", "--env=XDG_SESSION_TYPE=wayland", "--env=XDG_SESSION_DESKTOP=Hyprland", "--env=XDG_BACKEND=wayland", "--env=GDK_BACKEND=wayland", "--command=bash", "com.spotify.Client", "-c", "source /app/bin/spotify; wait"] },
        { label: "APPS",     icon: "apps",     cmd: ["wofi", "--show", "drun"] }
    ]

    NoirSurface {
        id: dockFrame
        anchors.left: dockWindow.isVertical ? parent.left : undefined
        anchors.verticalCenter: dockWindow.isVertical ? parent.verticalCenter : undefined
        anchors.bottom: !dockWindow.isVertical ? parent.bottom : undefined
        anchors.horizontalCenter: !dockWindow.isVertical ? parent.horizontalCenter : undefined

        width: dockWindow.isVertical ? 52 : (apps.length * 44 + Theme.spaceSm * 2)
        height: dockWindow.isVertical ? (apps.length * 46 + Theme.spaceMd * 2) : 52
        active: dockWindow.hoveredIndex >= 0

        Repeater {
            model: [
                { ax: 0, ay: 0, w: 7, h: 1 }, { ax: 0, ay: 0, w: 1, h: 7 },
                { ax: 1, ay: 0, w: 7, h: 1 }, { ax: 1, ay: 0, w: 1, h: 7 },
                { ax: 0, ay: 1, w: 7, h: 1 }, { ax: 0, ay: 1, w: 1, h: 7 },
                { ax: 1, ay: 1, w: 7, h: 1 }, { ax: 1, ay: 1, w: 1, h: 7 }
            ]
            Rectangle {
                required property var modelData
                x: modelData.ax === 0 ? -1 : dockFrame.width - modelData.w + 1
                y: modelData.ay === 0 ? -1 : dockFrame.height - modelData.h + 1
                width: modelData.w
                height: modelData.h
                color: Theme.ivory
            }
        }

        GridLayout {
            anchors.centerIn: parent
            columns: dockWindow.isVertical ? 1 : dockWindow.apps.length
            rowSpacing: Theme.spaceXs
            columnSpacing: Theme.spaceXs

            Repeater {
                model: dockWindow.apps

                Item {
                    required property var modelData
                    required property int index

                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40

                    readonly property bool isHovered: itemMouse.containsMouse

                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: -5
                        anchors.verticalCenter: parent.verticalCenter
                        width: 2
                        height: isHovered ? 16 : 0
                        color: Theme.pureWhite

                        Behavior on height {
                            SpringAnimation { spring: 5.5; damping: 0.35; epsilon: 0.25 }
                        }
                    }

                    NoirSurface {
                        anchors.fill: parent
                        elevated: isHovered
                        active: isHovered
                        border.color: isHovered ? Theme.ivory : "transparent"
                        color: isHovered ? Theme.graphite : "transparent"
                        scale: itemMouse.pressed ? 0.90 : (isHovered ? 1.04 : 1.0)

                        Behavior on scale {
                            SpringAnimation { spring: 6.0; damping: 0.32; epsilon: 0.005 }
                        }

                        NoirIcon {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            name: modelData.icon
                            iconColor: isHovered ? Theme.pureWhite : Theme.ivory
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: dockWindow.hoveredIndex = index
                        onExited: {
                            if (dockWindow.hoveredIndex === index)
                                dockWindow.hoveredIndex = -1;
                        }
                        onClicked: Quickshell.execDetached({ command: ["systemd-run", "--user", "--scope", "--quiet", "--"].concat(modelData.cmd) })
                    }
                }
            }
        }
    }

    NoirSurface {
        id: tooltip
        visible: dockWindow.isVertical && opacity > 0.01
        opacity: dockWindow.hoveredIndex >= 0 ? 1.0 : 0.0
        active: true

        x: dockFrame.x + dockFrame.width + (dockWindow.hoveredIndex >= 0 ? 10 : 2)
        y: dockFrame.y + Theme.spaceMd + Math.max(0, dockWindow.hoveredIndex) * 44 + 7

        width: tooltipText.implicitWidth + Theme.spaceMd * 2
        height: 26

        Behavior on opacity {
            NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
        }

        Behavior on x {
            SpringAnimation { spring: 5.0; damping: 0.34; epsilon: 0.25 }
        }

        Behavior on y {
            SpringAnimation { spring: 5.5; damping: 0.36; epsilon: 0.25 }
        }

        NoirText {
            id: tooltipText
            anchors.centerIn: parent
            text: dockWindow.hoveredIndex >= 0 ? dockWindow.apps[dockWindow.hoveredIndex].label : ""
            variant: "label"
            highlight: true
        }
    }
}
