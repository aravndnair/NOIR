pragma Singleton
import QtQuick
import Quickshell.Services.Mpris

QtObject {
    id: root

    readonly property var activePlayer: {
        const list = Mpris.players.values;
        for (let i = 0; i < list.length; i++) {
            if (list[i].isPlaying) return list[i];
        }
        for (let i = 0; i < list.length; i++) {
            if (list[i].trackTitle && list[i].trackTitle.length > 0) return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    readonly property bool hasPlayer: activePlayer !== null
    readonly property bool isPlaying: activePlayer ? activePlayer.isPlaying : false
    readonly property string title: activePlayer ? (activePlayer.trackTitle || "Unknown Track") : ""
    readonly property string artist: activePlayer ? (activePlayer.trackArtist || "NOW PLAYING") : ""
    readonly property string artUrl: activePlayer ? (activePlayer.trackArtUrl || "") : ""

    function toggle() {
        if (activePlayer && activePlayer.canTogglePlaying) activePlayer.togglePlaying();
    }

    function next() {
        if (activePlayer && activePlayer.canGoNext) activePlayer.next();
    }

    function previous() {
        if (activePlayer && activePlayer.canGoPrevious) activePlayer.previous();
    }
}
