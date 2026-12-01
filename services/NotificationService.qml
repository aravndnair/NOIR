pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

QtObject {
    id: root

    property var activeNotif: null
    property bool popupVisible: false
    property var history: []
    readonly property int count: history.length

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
                app: (n.appName && n.appName.length > 0) ? n.appName.toUpperCase() : "SYSTEM",
                summary: n.summary || "Notification",
                body: n.body || "",
                time: Qt.formatDateTime(new Date(), "HH:mm"),
                raw: n
            };
            root.history = [entry].concat(root.history).slice(0, 10);

            if (!ControlService.dndEnabled) {
                root.activeNotif = entry;
                root.popupVisible = true;
                root.hideTimer.restart();
                Quickshell.execDetached({
                    command: ["pw-play", Quickshell.env("HOME") + "/NOIR/assets/sounds/notify.wav"]
                });
            }
        }
    }

    function dismissActive() {
        hideTimer.stop();
        popupVisible = false;
        if (activeNotif && activeNotif.raw) {
            try { activeNotif.raw.dismiss(); } catch (e) {}
        }
    }

    function removeHistoryItem(idx) {
        if (idx < 0 || idx >= history.length) return;
        const item = history[idx];
        if (item && item.raw) {
            try { item.raw.dismiss(); } catch (e) {}
        }
        history = history.filter((_, i) => i !== idx);
    }

    function clearHistory() {
        for (let i = 0; i < history.length; i++) {
            if (history[i] && history[i].raw) {
                try { history[i].raw.dismiss(); } catch (e) {}
            }
        }
        history = [];
        hideTimer.stop();
        popupVisible = false;
    }
}
