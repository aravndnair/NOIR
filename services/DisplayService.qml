pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    readonly property string backendBin: {
        const home = Quickshell.env("HOME") || "";
        return home.length > 0 ? (home + "/.local/bin/noir-display") : "noir-display";
    }

    property string mode: "unknown"
    property bool hasExternal: false
    property bool hasInternal: true
    property bool statusReady: false
    property bool busy: false
    property string pendingTarget: ""
    property bool rollbackPending: false
    property double rollbackDeadlineMs: 0
    property int rollbackSecondsLeft: 0
    property string lastError: ""

    property bool _actionInFlight: false
    property bool _statusInFlight: false
    property bool _deadlineRefreshSent: false
    property bool _preserveErrorOnNextStatus: false
    property string _statusStdout: ""
    property string _statusStderr: ""
    property string _actionStdout: ""
    property string _actionStderr: ""

    function _updateCountdown() {
        if (!root.rollbackPending || root.rollbackDeadlineMs <= 0) {
            root.rollbackSecondsLeft = 0;
            return;
        }
        const remMs = root.rollbackDeadlineMs - Date.now();
        root.rollbackSecondsLeft = Math.max(0, Math.ceil(remMs / 1000.0));
        if (remMs <= 0 && !root._deadlineRefreshSent) {
            root._deadlineRefreshSent = true;
            root.refresh();
            postRollbackTimer.restart();
        }
    }

    function _applyVerifiedPayload(rawText, preserveError) {
        const trimmed = (rawText || "").trim();
        if (trimmed.length === 0) {
            root.lastError = "EMPTY OUTPUT";
            return false;
        }
        let data = null;
        try {
            data = JSON.parse(trimmed);
        } catch (e) {
            root.lastError = "BAD JSON";
            return false;
        }
        if (!data || typeof data !== "object" || typeof data.mode !== "string" || typeof data.hasExternal !== "boolean") {
            root.lastError = "BAD SCHEMA";
            return false;
        }

        const ints = Array.isArray(data.internals) ? data.internals : [];
        const hasInt = ints.length === 0 ? true : ints.some(i => i && i.connected !== false);

        root.mode = data.mode;
        root.hasExternal = data.hasExternal;
        root.hasInternal = hasInt;
        root.statusReady = true;
        if (!preserveError) {
            root.lastError = "";
        }

        const pending = Boolean(data.rollbackPending);
        let deadlineMs = 0;
        if (pending && data.rollbackDeadline !== undefined && data.rollbackDeadline !== null) {
            const sec = Number(data.rollbackDeadline);
            if (!Number.isNaN(sec) && sec > 0) {
                deadlineMs = sec * 1000.0;
            }
        }
        if (pending && deadlineMs <= 0) {
            deadlineMs = (root.rollbackPending && root.rollbackDeadlineMs > 0)
                ? root.rollbackDeadlineMs
                : (Date.now() + 30000);
        }

        root.rollbackDeadlineMs = pending ? deadlineMs : 0;
        root.rollbackPending = pending;
        root._deadlineRefreshSent = false;
        root._updateCountdown();

        if (!pending) {
            postRollbackTimer.stop();
        }
        return true;
    }

    function _extractError(stderrText, exitCode) {
        const lines = (stderrText || "").trim().split(/\r?\n/).filter(l => l.trim().length > 0);
        if (lines.length > 0) {
            let msg = lines[lines.length - 1].replace(/^Error:\s*/i, "").trim();
            if (msg.length > 26) msg = msg.slice(0, 26);
            return msg.toUpperCase();
        }
        return "ERR (" + exitCode + ")";
    }

    property Process statusProc: Process {
        command: [root.backendBin, "status"]
        running: false

        stdout: SplitParser {
            onRead: line => { root._statusStdout += line + "\n"; }
        }
        stderr: SplitParser {
            onRead: line => { root._statusStderr += line + "\n"; }
        }

        onExited: (exitCode, exitStatus) => {
            statusWatchdog.stop();
            root._statusInFlight = false;
            const keepErr = root._preserveErrorOnNextStatus;
            root._preserveErrorOnNextStatus = false;
            if (exitCode !== 0) {
                root.lastError = root._extractError(root._statusStderr, exitCode);
                return;
            }
            root._applyVerifiedPayload(root._statusStdout, keepErr);
        }
    }

    property Process actionProc: Process {
        command: [root.backendBin, "status"]
        running: false

        stdout: SplitParser {
            onRead: line => { root._actionStdout += line + "\n"; }
        }
        stderr: SplitParser {
            onRead: line => { root._actionStderr += line + "\n"; }
        }

        onExited: (exitCode, exitStatus) => {
            actionWatchdog.stop();
            root._actionInFlight = false;
            root.busy = false;
            root.pendingTarget = "";
            if (exitCode !== 0) {
                root.lastError = root._extractError(root._actionStderr, exitCode);
                root._preserveErrorOnNextStatus = true;
                root.refresh();
                return;
            }
            if (!root._applyVerifiedPayload(root._actionStdout, false)) {
                root._preserveErrorOnNextStatus = true;
                root.refresh();
            }
        }
    }

    property Timer countdownTimer: Timer {
        interval: 250
        repeat: true
        running: root.rollbackPending
        onTriggered: root._updateCountdown()
    }

    property Timer postRollbackTimer: Timer {
        interval: 1500
        repeat: false
        onTriggered: {
            if (root.rollbackPending) {
                root.refresh();
            }
        }
    }

    property Timer refreshDebounceTimer: Timer {
        interval: 350
        repeat: false
        onTriggered: root.refresh()
    }

    property Timer statusWatchdog: Timer {
        interval: 8000
        repeat: false
        onTriggered: {
            if (root._statusInFlight) {
                root._statusInFlight = false;
                root._preserveErrorOnNextStatus = false;
                if (statusProc.running) statusProc.running = false;
                root.lastError = "STATUS TIMEOUT";
            }
        }
    }

    property Timer actionWatchdog: Timer {
        interval: 12000
        repeat: false
        onTriggered: {
            if (root._actionInFlight) {
                root._actionInFlight = false;
                root.busy = false;
                root.pendingTarget = "";
                if (actionProc.running) actionProc.running = false;
                root.lastError = "ACTION TIMEOUT";
                root._preserveErrorOnNextStatus = true;
                root.refresh();
            }
        }
    }

    function refresh(clearErr) {
        if (clearErr === true) {
            root.lastError = "";
            root._preserveErrorOnNextStatus = false;
        }
        if (root._actionInFlight || root._statusInFlight || statusProc.running) return;
        root._statusStdout = "";
        root._statusStderr = "";
        root._statusInFlight = true;
        statusWatchdog.restart();
        statusProc.command = [root.backendBin, "status"];
        statusProc.running = true;
    }

    function scheduleRefresh() {
        refreshDebounceTimer.restart();
    }

    function _runAction(args, target) {
        if (root.busy || root._actionInFlight || actionProc.running) return;
        if (statusProc.running) {
            statusProc.running = false;
            root._statusInFlight = false;
            statusWatchdog.stop();
        }
        root.lastError = "";
        root._preserveErrorOnNextStatus = false;
        root.busy = true;
        root.pendingTarget = target;
        root._actionStdout = "";
        root._actionStderr = "";
        root._actionInFlight = true;
        actionWatchdog.restart();
        actionProc.command = [root.backendBin].concat(args);
        actionProc.running = true;
    }

    function setMode(target) {
        if (root.busy || !root.statusReady) return;
        if (root.rollbackPending) return;
        if (target !== "laptop" && !root.hasExternal) return;
        if (target === "laptop" && !root.hasInternal) return;
        if (target === root.mode) return;

        if (target === "external") {
            _runAction(["external", "--rollback", "30"], "external");
        } else if (target === "extend") {
            _runAction(["extend"], "extend");
        } else if (target === "laptop") {
            _runAction(["laptop"], "laptop");
        }
    }

    function confirm() {
        if (root.busy) return;
        _runAction(["confirm"], "confirm");
    }

    function recover() {
        if (root.busy) return;
        _runAction(["recover"], "recover");
    }

    Component.onCompleted: root.refresh()
}
