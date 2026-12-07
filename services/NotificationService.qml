pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

QtObject {
    id: root

    property var activeNotif: null
    property bool popupVisible: false
    property var history: []
    property var connectedClosedIds: ({})
    readonly property int count: history.length
    readonly property int unreadCount: {
        let u = 0;
        for (let i = 0; i < history.length; i++) {
            if (!history[i].read) u++;
        }
        return u;
    }

    property Timer hideTimer: Timer {
        interval: 4500
        onTriggered: root.popupVisible = false
    }

    function findLiveNotification(notifId) {
        if (notifId === undefined || notifId === null || !server.trackedNotifications) return null;
        const list = server.trackedNotifications.values;
        for (let i = 0; i < list.length; i++) {
            const n = list[i];
            if (n && n.id === notifId) return n;
        }
        return null;
    }

    function snapshotNotification(n) {
        const actionList = [];
        if (n.actions) {
            for (let i = 0; i < n.actions.length; i++) {
                const a = n.actions[i];
                if (a) {
                    actionList.push({
                        identifier: String(a.identifier || ""),
                        text: String(a.text || "")
                    });
                }
            }
        }
        return {
            id: Number(n.id),
            app: (n.appName && n.appName.length > 0) ? String(n.appName).toUpperCase() : "SYSTEM",
            summary: String(n.summary || "Notification"),
            body: String(n.body || ""),
            time: Qt.formatDateTime(new Date(), "HH:mm"),
            urgency: Number(n.urgency),
            appIcon: String(n.appIcon || ""),
            read: false,
            expired: false,
            actions: actionList
        };
    }

    function markExpired(notifId) {
        let changed = false;
        const next = [];
        for (let i = 0; i < history.length; i++) {
            const h = history[i];
            if (h.id === notifId && !h.expired) {
                next.push(Object.assign({}, h, { expired: true }));
                changed = true;
            } else {
                next.push(h);
            }
        }
        if (changed) history = next;
    }

    property NotificationServer server: NotificationServer {
        bodySupported: true
        actionsSupported: true

        onNotification: n => {
            n.tracked = true;
            const entry = root.snapshotNotification(n);
            const nid = entry.id;

            if (!root.connectedClosedIds[nid]) {
                root.connectedClosedIds[nid] = true;
                n.closed.connect(() => {
                    delete root.connectedClosedIds[nid];
                    root.markExpired(nid);
                });
            }

            const combined = [entry].concat(root.history.filter(h => h.id !== nid));
            if (combined.length > 10) {
                for (let i = 10; i < combined.length; i++) {
                    const evicted = root.findLiveNotification(combined[i].id);
                    if (evicted) evicted.tracked = false;
                }
            }
            root.history = combined.slice(0, 10);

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
        if (activeNotif) {
            const live = findLiveNotification(activeNotif.id);
            if (live) live.dismiss();
        }
    }

    function removeHistoryItem(idx) {
        if (idx < 0 || idx >= history.length) return;
        const item = history[idx];
        const live = findLiveNotification(item.id);
        if (live) live.dismiss();
        history = history.filter((_, i) => i !== idx);
    }

    function clearHistory() {
        const tracked = server.trackedNotifications ? server.trackedNotifications.values.slice() : [];
        for (let i = 0; i < tracked.length; i++) {
            if (tracked[i]) tracked[i].dismiss();
        }
        history = [];
        activeNotif = null;
        hideTimer.stop();
        popupVisible = false;
    }

    function markAllRead() {
        const next = [];
        for (let i = 0; i < history.length; i++) {
            next.push(Object.assign({}, history[i], { read: true }));
        }
        history = next;
    }

    function invokeAction(notifId, actionId) {
        const live = findLiveNotification(notifId);
        if (!live || !live.actions) return false;
        for (let i = 0; i < live.actions.length; i++) {
            const a = live.actions[i];
            if (a && a.identifier === actionId) {
                a.invoke();
                return true;
            }
        }
        return false;
    }
}
