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

    readonly property var currentMonitor: wsWindow.screen
        ? Hyprland.monitorFor(wsWindow.screen)
        : null

    readonly property string monitorName: currentMonitor
        ? currentMonitor.name
        : (wsWindow.screen ? wsWindow.screen.name : "")

    readonly property int monitorActiveWsId: currentMonitor && currentMonitor.activeWorkspace
        ? currentMonitor.activeWorkspace.id
        : -1

    readonly property bool isMonitorFocused: currentMonitor ? currentMonitor.focused : false

    function isWorkspaceActiveElsewhere(wsId) {
        const list = Hyprland.monitors.values;
        let found = false;
        for (let i = 0; i < list.length; i++) {
            const m = list[i];
            const activeWs = m.activeWorkspace;
            if (m.name !== wsWindow.monitorName && activeWs && activeWs.id === wsId) {
                found = true;
            }
        }
        return found;
    }

    function workspaceHasWindows(wsId) {
        let found = false;
        const wsList = Hyprland.workspaces.values;
        for (let i = 0; i < wsList.length; i++) {
            const ws = wsList[i];
            if (ws.id === wsId) {
                if (ws.toplevels && ws.toplevels.values.length > 0) found = true;
                if (ws.lastIpcObject && ws.lastIpcObject.windows > 0) found = true;
            }
        }
        const tlList = Hyprland.toplevels.values;
        for (let j = 0; j < tlList.length; j++) {
            const tl = tlList[j];
            if (tl.workspace && tl.workspace.id === wsId) found = true;
        }
        return found;
    }

    function stateForWorkspace(wsId) {
        if (monitorActiveWsId === wsId) return "active-here";
        if (isWorkspaceActiveElsewhere(wsId)) return "active-elsewhere";
        if (workspaceHasWindows(wsId)) return "occupied";
        return "empty";
    }

    function triggerWorkspace(wsId) {
        const safeMon = monitorName.replace(/["\\]/g, "");
        if (safeMon.length > 0 && !isMonitorFocused) {
            Quickshell.execDetached({
                command: [
                    "hyprctl", "--batch",
                    "dispatch hl.dsp.focus({ monitor = \"" + safeMon + "\" }) ; dispatch hl.dsp.focus({ workspace = " + wsId + ", on_current_monitor = true })"
                ]
            });
        } else {
            Quickshell.execDetached({
                command: [
                    "hyprctl", "dispatch",
                    "hl.dsp.focus({ workspace = " + wsId + ", on_current_monitor = true })"
                ]
            });
        }
    }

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
                    readonly property bool isActiveHere: wsWindow.monitorActiveWsId === wsId
                    readonly property bool isActiveElsewhere: !isActiveHere && wsWindow.isWorkspaceActiveElsewhere(wsId)
                    readonly property bool hasWindows: wsWindow.workspaceHasWindows(wsId)

                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radiusSharp
                        color: isActiveHere
                            ? Theme.ivory
                            : (wsMouse.containsMouse ? Theme.graphite : "transparent")
                        border.width: (!isActiveHere && (isActiveElsewhere || wsMouse.containsMouse)) ? 1 : 0
                        border.color: Theme.charcoal

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        NoirText {
                            anchors.centerIn: parent
                            text: wsId
                            variant: "mono"
                            font.pixelSize: 11
                            color: isActiveHere
                                ? Theme.obsidian
                                : ((isActiveElsewhere || hasWindows) ? Theme.ivory : Theme.midGrey)
                        }
                    }

                    MouseArea {
                        id: wsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wsWindow.triggerWorkspace(wsId)
                    }
                }
            }
        }
    }
}
