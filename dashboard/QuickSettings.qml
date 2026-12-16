import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../config"
import "../components"
import "../services"

PanelWindow {
    id: qsWindow

    property bool open: false
    property bool minimized: false
    property string pendingPower: ""

    Timer {
        id: confirmResetTimer
        interval: 3000
        onTriggered: qsWindow.pendingPower = ""
    }

    Connections {
        target: DisplayService
        function onRollbackPendingChanged() {
            if (DisplayService.rollbackPending) {
                qsWindow.minimized = false;
                qsWindow.open = true;
            }
        }
    }

    Component.onCompleted: {
        if (DisplayService.rollbackPending) {
            qsWindow.minimized = false;
            qsWindow.open = true;
        }
    }

    anchors.top: true
    anchors.right: true
    margins.top: minimized ? 48 : 8
    margins.right: minimized ? 0 : 12
    exclusiveZone: 0

    implicitWidth: 320
    implicitHeight: 500
    color: "transparent"

    mask: Region {
        item: container
    }

    NoirSurface {
        id: container
        anchors.top: parent.top
        anchors.right: parent.right
        clip: true

        active: qsHover.hovered || qsWindow.open

        width: qsWindow.minimized
            ? 18
            : (qsWindow.open ? 304 : (qsHover.hovered ? 244 : 236))
        height: qsWindow.minimized
            ? 34
            : (qsWindow.open ? (DisplayService.rollbackPending ? 464 : 428) : 32)

        Behavior on width {
            SpringAnimation { spring: 4.5; damping: 0.32; epsilon: 0.25 }
        }

        Behavior on height {
            SpringAnimation { spring: 4.5; damping: 0.32; epsilon: 0.25 }
        }

        HoverHandler {
            id: qsHover
        }

        // Minimized edge tab
        Item {
            anchors.fill: parent
            visible: qsWindow.minimized

            NoirText {
                anchors.centerIn: parent
                text: "‹"
                variant: "mono"
                highlight: qsHover.hovered
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: qsWindow.minimized = false
            }
        }

        // Normal top compact status bar
        Item {
            id: topStrip
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 32
            visible: !qsWindow.minimized

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        qsWindow.open = false;
                        qsWindow.pendingPower = "";
                        qsWindow.minimized = true;
                    } else {
                        qsWindow.open = !qsWindow.open;
                        qsWindow.pendingPower = "";
                        if (qsWindow.open) {
                            ControlService.refresh();
                            DisplayService.refresh(true);
                        }
                    }
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.spaceSm
                anchors.rightMargin: Theme.spaceMd
                spacing: Theme.spaceSm

                Item {
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 20

                    NoirText {
                        anchors.centerIn: parent
                        text: "—"
                        variant: "mono"
                        font.pixelSize: 10
                        highlight: minMouse.containsMouse
                        muted: !minMouse.containsMouse
                    }

                    MouseArea {
                        id: minMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            qsWindow.open = false;
                            qsWindow.pendingPower = "";
                            qsWindow.minimized = true;
                        }
                    }
                }

                Rectangle { width: 1; height: 10; color: Theme.borderSubtle }

                NoirText {
                    text: ControlService.wifiEnabled ? "WIFI" : "NO-NET"
                    variant: "label"
                    highlight: ControlService.wifiEnabled
                }

                Rectangle { width: 1; height: 10; color: Theme.borderSubtle }

                NoirText {
                    text: "BT"
                    variant: "label"
                    highlight: ControlService.btEnabled
                }

                Rectangle { width: 1; height: 10; color: Theme.borderSubtle }

                NoirText {
                    text: OsdService.muted ? "MUTE" : (OsdService.volumePercent + "%")
                    variant: "mono"
                    font.pixelSize: 11
                    muted: OsdService.muted
                }

                Item { Layout.fillWidth: true }

                Rectangle { width: 1; height: 10; color: Theme.borderSubtle }

                NoirText {
                    text: (ControlService.batteryCharging ? "+" : "") + ControlService.batteryPercent + "%"
                    variant: "mono"
                    font.pixelSize: 11
                    highlight: ControlService.batteryCharging
                }
            }
        }

        // Expanded Quick Settings drawer
        ColumnLayout {
            id: drawer
            anchors.top: topStrip.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: Theme.spaceMd
            anchors.rightMargin: Theme.spaceMd
            anchors.bottomMargin: Theme.spaceMd
            spacing: Theme.spaceMd

            opacity: (qsWindow.open && !qsWindow.minimized) ? 1.0 : 0.0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.borderSubtle
            }

            // WI-FI, BT, DND toggle tiles
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceSm

                Repeater {
                    model: [
                        { id: "wifi", title: "WI-FI", sub: ControlService.wifiSsid, on: ControlService.wifiEnabled },
                        { id: "bt",   title: "BT",    sub: ControlService.btEnabled ? "ON" : "OFF", on: ControlService.btEnabled },
                        { id: "dnd",  title: "DND",   sub: ControlService.dndEnabled ? "ON" : "OFF", on: ControlService.dndEnabled }
                    ]

                    Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 52
                        radius: Theme.radiusSharp
                        color: modelData.on ? Theme.ivory : (tileMouse.containsMouse ? Theme.graphite : Theme.obsidian)
                        border.width: 1
                        border.color: modelData.on ? Theme.pureWhite : (tileMouse.containsMouse ? Theme.ivory : Theme.charcoal)

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 2

                            NoirText {
                                text: modelData.title
                                variant: "label"
                                color: modelData.on ? Theme.obsidian : Theme.ivory
                            }

                            NoirText {
                                text: modelData.sub
                                variant: "mono"
                                font.pixelSize: 10
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                color: modelData.on ? Theme.charcoal : Theme.midGrey
                            }
                        }

                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) {
                                    if (modelData.id === "wifi") {
                                        qsWindow.open = false;
                                        Quickshell.execDetached({ command: ["kcmshell6", "kcm_networkmanagement"] });
                                    } else if (modelData.id === "bt") {
                                        qsWindow.open = false;
                                        Quickshell.execDetached({ command: ["kcmshell6", "kcm_bluetooth"] });
                                    }
                                    return;
                                }
                                if (modelData.id === "wifi") ControlService.toggleWifi();
                                else if (modelData.id === "bt") ControlService.toggleBluetooth();
                                else if (modelData.id === "dnd") ControlService.toggleDnd();
                            }
                        }
                    }
                }
            }

            // Volume slider
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    NoirText {
                        text: OsdService.muted ? "VOLUME // MUTED" : "VOLUME"
                        variant: "label"
                        highlight: !OsdService.muted

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ControlService.toggleMute()
                        }
                    }
                    Item { Layout.fillWidth: true }
                    NoirText {
                        text: OsdService.muted ? "0%" : (OsdService.volumePercent + "%")
                        variant: "mono"
                        font.pixelSize: 11
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 14

                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; color: Theme.charcoal }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(parent.width * (OsdService.muted ? 0 : OsdService.volume)); height: 4; color: Theme.ivory }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onPressed: mouse => ControlService.setVolume((mouse.x / width) * 100)
                        onPositionChanged: mouse => { if (pressed) ControlService.setVolume((mouse.x / width) * 100); }
                    }
                }
            }

            // Brightness slider
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    NoirText { text: "BRIGHTNESS"; variant: "label"; highlight: true }
                    Item { Layout.fillWidth: true }
                    NoirText { text: ControlService.brightnessPercent + "%"; variant: "mono"; font.pixelSize: 11 }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 14

                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; color: Theme.charcoal }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(parent.width * (ControlService.brightnessPercent / 100.0)); height: 4; color: Theme.ivory }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onPressed: mouse => ControlService.setBrightness((mouse.x / width) * 100)
                        onPositionChanged: mouse => { if (pressed) ControlService.setBrightness((mouse.x / width) * 100); }
                    }
                }
            }

            // Displays mode selector: EXTEND · EXTERNAL · LAPTOP
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    NoirText {
                        text: "DISPLAYS"
                        variant: "label"
                        highlight: true
                    }
                    Item { Layout.fillWidth: true }
                    NoirText {
                        variant: "mono"
                        font.pixelSize: 10
                        highlight: DisplayService.lastError.length > 0
                        muted: DisplayService.lastError.length === 0
                        elide: Text.ElideRight
                        Layout.maximumWidth: 165
                        text: {
                            if (DisplayService.lastError.length > 0) return DisplayService.lastError;
                            if (DisplayService.busy) return "SWITCHING...";
                            if (DisplayService.statusReady && !DisplayService.hasExternal) return "NO EXT";
                            return "";
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: [
                            { id: "extend",   label: "EXTEND" },
                            { id: "external", label: "EXTERNAL" },
                            { id: "laptop",   label: "LAPTOP" }
                        ]

                        Rectangle {
                            required property var modelData
                            readonly property bool available: modelData.id === "laptop" ? DisplayService.hasInternal : DisplayService.hasExternal
                            readonly property bool selected: DisplayService.mode === modelData.id
                            readonly property bool enabledBtn: DisplayService.statusReady && available && !DisplayService.busy && !DisplayService.rollbackPending

                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: Theme.radiusSharp
                            opacity: (available || selected) ? 1.0 : 0.35
                            color: selected
                                ? Theme.ivory
                                : (dispMouse.containsMouse && enabledBtn ? Theme.graphite : Theme.obsidian)
                            border.width: 1
                            border.color: selected
                                ? Theme.pureWhite
                                : (dispMouse.containsMouse && enabledBtn ? Theme.ivory : Theme.charcoal)

                            Behavior on color { ColorAnimation { duration: Theme.animFast } }

                            NoirText {
                                anchors.centerIn: parent
                                text: modelData.label
                                variant: "label"
                                font.pixelSize: 9
                                color: selected ? Theme.obsidian : (dispMouse.containsMouse && enabledBtn ? Theme.pureWhite : Theme.ivory)
                            }

                            MouseArea {
                                id: dispMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: enabledBtn
                                cursorShape: enabledBtn ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: DisplayService.setMode(modelData.id)
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: DisplayService.rollbackPending

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: Theme.radiusSharp
                        color: keepMouse.containsMouse && !DisplayService.busy ? Theme.pureWhite : Theme.ivory
                        border.width: 1
                        border.color: Theme.pureWhite

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        NoirText {
                            anchors.centerIn: parent
                            text: "KEEP (" + DisplayService.rollbackSecondsLeft + "s)"
                            variant: "label"
                            font.pixelSize: 9
                            color: Theme.obsidian
                        }

                        MouseArea {
                            id: keepMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !DisplayService.busy
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: DisplayService.confirm()
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: Theme.radiusSharp
                        color: revertMouse.containsMouse && !DisplayService.busy ? Theme.graphite : Theme.obsidian
                        border.width: 1
                        border.color: revertMouse.containsMouse && !DisplayService.busy ? Theme.pureWhite : Theme.ivory

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }

                        NoirText {
                            anchors.centerIn: parent
                            text: "REVERT"
                            variant: "label"
                            font.pixelSize: 9
                            color: revertMouse.containsMouse && !DisplayService.busy ? Theme.pureWhite : Theme.ivory
                        }

                        MouseArea {
                            id: revertMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !DisplayService.busy
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: DisplayService.recover()
                        }
                    }
                }
            }

            // Power Mode selector: QUIET · BALANCED · PERF
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 5

                NoirText {
                    text: Theme.grace ? "BAYLE  //  POWER MODE" : "POWER MODE"
                    variant: "label"
                    highlight: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: [
                            { id: "power-saver", label: "QUIET" },
                            { id: "balanced",    label: "BALANCED" },
                            { id: "performance", label: "PERF" }
                        ]

                        Rectangle {
                            required property var modelData
                            readonly property bool selected: ControlService.powerProfile === modelData.id

                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: Theme.radiusSharp
                            color: selected
                                ? Theme.ivory
                                : (modeMouse.containsMouse ? Theme.graphite : Theme.obsidian)
                            border.width: 1
                            border.color: selected
                                ? Theme.pureWhite
                                : (modeMouse.containsMouse ? Theme.ivory : Theme.charcoal)

                            Behavior on color { ColorAnimation { duration: Theme.animFast } }

                            NoirText {
                                anchors.centerIn: parent
                                text: modelData.label
                                variant: "label"
                                font.pixelSize: 9
                                color: selected ? Theme.obsidian : (modeMouse.containsMouse ? Theme.pureWhite : Theme.ivory)
                            }

                            MouseArea {
                                id: modeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ControlService.setPowerProfile(modelData.id)
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.borderSubtle
            }

            // Sleek monochrome Power Row: LOCK · SLEEP · REBOOT · OFF
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { id: "lock",   label: "LOCK",   confirm: false },
                        { id: "sleep",  label: "SLEEP",  confirm: false },
                        { id: "reboot", label: "REBOOT", confirm: true  },
                        { id: "off",    label: "OFF",    confirm: true  }
                    ]

                    Rectangle {
                        required property var modelData
                        readonly property bool isArmed: qsWindow.pendingPower === modelData.id

                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: Theme.radiusSharp
                        color: isArmed
                            ? Theme.ivory
                            : (pwrMouse.containsMouse ? Theme.graphite : Theme.obsidian)
                        border.width: 1
                        border.color: (isArmed || pwrMouse.containsMouse) ? Theme.ivory : Theme.charcoal
                        scale: pwrMouse.pressed ? 0.94 : 1.0

                        Behavior on color { ColorAnimation { duration: Theme.animFast } }
                        Behavior on scale { SpringAnimation { spring: 7.0; damping: 0.35; epsilon: 0.005 } }

                        NoirText {
                            anchors.centerIn: parent
                            text: isArmed ? "SURE?" : modelData.label
                            variant: "label"
                            font.pixelSize: 9
                            color: isArmed ? Theme.obsidian : (pwrMouse.containsMouse ? Theme.pureWhite : Theme.ivory)
                        }

                        MouseArea {
                            id: pwrMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.confirm && !isArmed) {
                                    qsWindow.pendingPower = modelData.id;
                                    confirmResetTimer.restart();
                                    return;
                                }
                                qsWindow.pendingPower = "";
                                qsWindow.open = false;
                                if (modelData.id === "lock") {
                                    Quickshell.execDetached({ command: ["sh", "-c", "bash ~/NOIR/grace/control lock"] });
                                } else if (modelData.id === "sleep") {
                                    Quickshell.execDetached({ command: ["systemctl", "suspend"] });
                                } else if (modelData.id === "reboot") {
                                    Quickshell.execDetached({ command: ["systemctl", "reboot"] });
                                } else if (modelData.id === "off") {
                                    Quickshell.execDetached({ command: ["systemctl", "poweroff"] });
                                }
                            }
                        }
                    }
                }
            }

            // Battery status footer
            RowLayout {
                Layout.fillWidth: true
                NoirText {
                    text: ControlService.batteryCharging ? "POWER // CHARGING" : "POWER // ON BATTERY"
                    variant: "label"
                }
                Item { Layout.fillWidth: true }
                NoirText {
                    text: ControlService.batteryPercent + "%"
                    variant: "mono"
                    font.pixelSize: 11
                }
            }
        }
    }
}
