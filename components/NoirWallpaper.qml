import Quickshell
import Quickshell.Wayland
import QtQuick
import "../config"

PanelWindow {
    id: wallpaperWindow

    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "noir-wallpaper"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    color: Theme.obsidian

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // 1. Background layer: B&W matte + grain wallpaper
    Image {
        anchors.fill: parent
        source: Theme.grace ? "" : Qt.resolvedUrl("../assets/wallpapers/resized-Code_Generated_Image.jpg")
        fillMode: Image.PreserveAspectCrop
        horizontalAlignment: Image.AlignHCenter
        verticalAlignment: Image.AlignVCenter
        asynchronous: false
        smooth: true
        mipmap: true
    }

    Loader {
        anchors.fill: parent
        active: Theme.grace
        sourceComponent: Component { GraceWallpaper {} }
    }

    // 2. Middle layer: Zemon-style block clock (always visible, matte Ivory)
    BlockClock {
        id: bigClock
        visible: !Theme.grace
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: -Math.round(parent.width * 0.09)
        y: Math.round(parent.height * 0.10)
        timeString: Qt.formatDateTime(clock.date, "HH:mm")
        cellSize: 40
        cellGap: 0
        digitSpacing: 20
        colonExtraGap: 52
        blockColor: "#B8E8E8E5"
    }

    // 2.5 Soft radial fade behind the sculpture's head/neck
    Canvas {
        visible: !Theme.grace
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            const cx = width * 0.41;
            const cy = height * 0.27;
            const r  = width * 0.16;
            const grad = ctx.createRadialGradient(cx, cy, r * 0.20, cx, cy, r);
            grad.addColorStop(0.0, "rgba(11, 11, 11, 0.92)");
            grad.addColorStop(0.55, "rgba(11, 11, 11, 0.55)");
            grad.addColorStop(1.0, "rgba(11, 11, 11, 0.0)");
            ctx.fillStyle = grad;
            ctx.fillRect(0, 0, width, height);
        }
    }

    // Date positioned cleanly below the clock in the open dark space on the left
    Text {
        x: Math.round(parent.width * 0.14)
        visible: !Theme.grace
        y: Math.round(parent.height * 0.38)
        text: Qt.formatDateTime(clock.date, "dddd // dd MMM").toUpperCase()
        font.family: Theme.fontMono
        font.weight: Font.Bold
        font.pixelSize: 13
        font.letterSpacing: 5.0
        color: "#AAE8E8E5"
        renderType: Text.NativeRendering
    }

    // 3. Foreground layer: Sculpture cutout registered identically over background
    Image {
        anchors.fill: parent
        source: Qt.resolvedUrl("../assets/wallpapers/resized-Code_Generated_Image_fg.png")
        visible: !Theme.grace
        fillMode: Image.PreserveAspectCrop
        horizontalAlignment: Image.AlignHCenter
        verticalAlignment: Image.AlignVCenter
        asynchronous: false
        smooth: true
        mipmap: true
    }

    Column {
        visible: Theme.grace
        x: parent.width * 0.09
        y: parent.height * 0.32
        spacing: 12
        Text {
            text: "G R A C E    /    " + Qt.formatDateTime(clock.date, "ddd dd MMM").toUpperCase()
            color: Theme.ivory
            font.family: Theme.fontMono
            font.letterSpacing: 2
            font.pixelSize: 13
        }
        BlockClock {
            timeString: Qt.formatDateTime(clock.date, "HH:mm")
            cellSize: Math.max(8, Math.round(wallpaperWindow.width * 0.012))
            cellGap: 1
            digitSpacing: Math.round(cellSize * 0.65)
            colonExtraGap: Math.round(cellSize * 0.35)
            blockColor: Theme.ivory
        }
        Rectangle {
            width: 188
            height: 36
            border.color: Theme.ivory
            color: toggle.containsMouse ? Theme.graphite : "transparent"
            Text {
                anchors.centerIn: parent
                text: Theme.muted ? "UNLOCK  /  MUTED" : "UNLOCK  /  SOUND ON"
                font.family: Theme.fontMono
                font.letterSpacing: 1
                font.pixelSize: 12
                color: Theme.ivory
            }
            MouseArea {
                id: toggle
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/NOIR/grace/control", "mute"])
            }
        }
    }
}
