pragma Singleton
import QtQuick
import Quickshell.Services.Pipewire

QtObject {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool ready: Pipewire.ready && sink !== null && sink.audio !== null

    // Keeps PipeWire volume & mute properties reactive with zero polling
    property PwObjectTracker tracker: PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    readonly property real volume: ready ? Math.min(1.0, Math.max(0.0, sink.audio.volume)) : 0.0
    readonly property int volumePercent: Math.round(volume * 100)
    readonly property bool muted: ready ? sink.audio.muted : false

    property bool active: false
    property string mode: "volume"
    property bool _armed: false

    // Prevent the HUD from popping up during initial startup sync
    property Timer armTimer: Timer {
        interval: 600
        running: true
        onTriggered: root._armed = true
    }

    property Timer hideTimer: Timer {
        interval: 1800
        onTriggered: root.active = false
    }

    function triggerVolume() {
        if (!_armed) return;
        mode = "volume";
        active = true;
        hideTimer.restart();
    }

    onVolumePercentChanged: triggerVolume()
    onMutedChanged: triggerVolume()
}
