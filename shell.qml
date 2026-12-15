import Quickshell
import Quickshell.Hyprland
import QtQuick
import "./components"
import "./island"
import "./dock"
import "./dashboard"
import "./services"

ShellRoot {
    id: root
    settings.watchFiles: false

    property bool pendingMonitorWsSync: false
    property bool pendingToplevelSync: false

    Timer {
        id: hyprSyncTimer
        interval: 16
        repeat: false
        onTriggered: {
            const doMonWs = root.pendingMonitorWsSync;
            const doTl = root.pendingToplevelSync;
            root.pendingMonitorWsSync = false;
            root.pendingToplevelSync = false;
            if (doMonWs) {
                Hyprland.refreshMonitors();
            }
            if (doMonWs || doTl) {
                Hyprland.refreshWorkspaces();
            }
            if (doTl) {
                Hyprland.refreshToplevels();
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const n = event.name;
            let matched = false;
            if (n === "workspace" || n === "workspacev2"
                || n === "moveworkspace" || n === "moveworkspacev2"
                || n === "focusedmon" || n === "focusedmonv2"
                || n === "destroyworkspace" || n === "destroyworkspacev2"
                || n === "createworkspace" || n === "createworkspacev2") {
                root.pendingMonitorWsSync = true;
                matched = true;
            } else if (n === "openwindow" || n === "closewindow"
                || n === "movewindow" || n === "movewindowv2") {
                root.pendingToplevelSync = true;
                matched = true;
            } else if (n === "monitoradded" || n === "monitoraddedv2"
                || n === "monitorremoved" || n === "monitorremovedv2") {
                DisplayService.scheduleRefresh();
            }
            if (matched && !hyprSyncTimer.running) {
                hyprSyncTimer.start();
            }
        }
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: perScreen
            required property var modelData

            NoirWallpaper { screen: perScreen.modelData }
            WorkspaceBar { screen: perScreen.modelData }
            NoirDock { screen: perScreen.modelData }
            SystemPanel { screen: perScreen.modelData }
            DynamicIsland { screen: perScreen.modelData }
            QuickSettings { screen: perScreen.modelData }
        }
    }
}
