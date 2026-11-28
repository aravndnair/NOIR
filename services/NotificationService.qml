pragma Singleton
import QtQuick
import Quickshell.Services.Notifications

QtObject {
    id: root

    property var activeNotif: null
    property bool popupVisible: false
    property var history: []

    property Timer hideTimer: Timer {
        interval: 4500
        onTriggered: root.popupVisible = false
    }

    property NotificationServer server: NotificationServer {
        bodySupported: true
        actionsSupported: true

        onNotification: n => {
            n.tracked = true;
            const entry = {
                app: (n.appName && n.appName.length > 0) ? n.appName : "SYSTEM",
                summary: n.summary || "Notification",
                body: n.body || "",
                raw: n
            };
            root.history = [entry].concat(root.history).slice(0, 10);

            if (!ControlService.dndEnabled) {
                root.activeNotif = entry;
                root.popupVisible = true;
                root.hideTimer.restart();
            }
        }
    }

    function dismissActive() {
        hideTimer.stop();
        popupVisible = false;
        if (activeNotif && activeNotif.raw) {
            activeNotif.raw.dismiss();
        }
    }
}
