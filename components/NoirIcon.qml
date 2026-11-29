import QtQuick
import "../config"

Item {
    id: root

    // System: "cpu", "ram", "gpu", "nvme"
    // Dock:   "terminal", "browser", "files", "music", "apps"
    property string name: "cpu"
    property color iconColor: Theme.ivory

    width: 14
    height: 14

    onIconColorChanged: vectorCanvas.requestPaint()
    onNameChanged: vectorCanvas.requestPaint()

    // --- SYSTEM PANEL PIXEL-CRISP ICONS ---
    Item {
        anchors.fill: parent
        visible: root.name === "cpu"

        Rectangle { anchors.centerIn: parent; width: 8; height: 8; color: "transparent"; border.width: 1; border.color: root.iconColor }
        Rectangle { anchors.centerIn: parent; width: 2; height: 2; color: root.iconColor }
        Rectangle { x: 4; y: 0; width: 1; height: 2; color: root.iconColor }
        Rectangle { x: 9; y: 0; width: 1; height: 2; color: root.iconColor }
        Rectangle { x: 4; y: 12; width: 1; height: 2; color: root.iconColor }
        Rectangle { x: 9; y: 12; width: 1; height: 2; color: root.iconColor }
        Rectangle { x: 0; y: 4; width: 2; height: 1; color: root.iconColor }
        Rectangle { x: 0; y: 9; width: 2; height: 1; color: root.iconColor }
        Rectangle { x: 12; y: 4; width: 2; height: 1; color: root.iconColor }
        Rectangle { x: 12; y: 9; width: 2; height: 1; color: root.iconColor }
    }

    Item {
        anchors.fill: parent
        visible: root.name === "ram"

        Rectangle { x: 0; y: 3; width: 14; height: 7; color: "transparent"; border.width: 1; border.color: root.iconColor }
        Rectangle { x: 3; y: 5; width: 2; height: 3; color: root.iconColor }
        Rectangle { x: 6; y: 5; width: 2; height: 3; color: root.iconColor }
        Rectangle { x: 9; y: 5; width: 2; height: 3; color: root.iconColor }
        Rectangle { x: 2; y: 11; width: 2; height: 1; color: root.iconColor }
        Rectangle { x: 6; y: 11; width: 2; height: 1; color: root.iconColor }
        Rectangle { x: 10; y: 11; width: 2; height: 1; color: root.iconColor }
    }

    Item {
        anchors.fill: parent
        visible: root.name === "gpu"

        Rectangle { x: 1; y: 3; width: 12; height: 8; color: "transparent"; border.width: 1; border.color: root.iconColor }
        Rectangle { x: 0; y: 2; width: 1; height: 10; color: root.iconColor }
        Rectangle { x: 4; y: 5; width: 4; height: 4; color: "transparent"; border.width: 1; border.color: root.iconColor }
        Rectangle { x: 10; y: 5; width: 1; height: 4; color: root.iconColor }
    }

    Item {
        anchors.fill: parent
        visible: root.name === "nvme"

        Rectangle { x: 1; y: 3; width: 12; height: 8; color: "transparent"; border.width: 1; border.color: root.iconColor }
        Rectangle { x: 3; y: 6; width: 5; height: 1; color: root.iconColor }
        Rectangle { x: 10; y: 6; width: 1; height: 2; color: root.iconColor }
    }

    // --- ARCHITECTURAL VECTOR DOCK ICONS ---
    Canvas {
        id: vectorCanvas
        anchors.fill: parent
        visible: root.name === "terminal" || root.name === "browser" || root.name === "files" || root.name === "music" || root.name === "apps"

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.strokeStyle = root.iconColor;
            ctx.fillStyle = root.iconColor;
            ctx.lineWidth = 1.4;
            ctx.lineCap = "square";
            ctx.lineJoin = "miter";

            const w = width;
            const h = height;

            if (root.name === "terminal") {
                ctx.strokeRect(1.5, 2.5, w - 3, h - 5);
                ctx.beginPath();
                ctx.moveTo(w * 0.28, h * 0.38);
                ctx.lineTo(w * 0.44, h * 0.52);
                ctx.lineTo(w * 0.28, h * 0.66);
                ctx.moveTo(w * 0.52, h * 0.66);
                ctx.lineTo(w * 0.72, h * 0.66);
                ctx.stroke();
            } else if (root.name === "browser") {
                const cx = w / 2, cy = h / 2, r = w * 0.41;
                // Outer globe circle
                ctx.beginPath();
                ctx.arc(cx, cy, r, 0, Math.PI * 2);
                ctx.stroke();
                // Equator line
                ctx.beginPath();
                ctx.moveTo(cx - r, cy);
                ctx.lineTo(cx + r, cy);
                ctx.stroke();
                // Vertical meridian ellipse
                ctx.save();
                ctx.translate(cx, cy);
                ctx.scale(0.46, 1.0);
                ctx.beginPath();
                ctx.arc(0, 0, r, 0, Math.PI * 2);
                ctx.stroke();
                ctx.restore();
            } else if (root.name === "files") {
                ctx.beginPath();
                ctx.moveTo(1.5, h * 0.22);
                ctx.lineTo(w * 0.42, h * 0.22);
                ctx.lineTo(w * 0.52, h * 0.34);
                ctx.lineTo(w - 1.5, h * 0.34);
                ctx.lineTo(w - 1.5, h - 2.5);
                ctx.lineTo(1.5, h - 2.5);
                ctx.closePath();
                ctx.stroke();
            } else if (root.name === "music") {
                // Crisp beamed eighth-note
                ctx.beginPath();
                ctx.moveTo(w * 0.36, h * 0.72);
                ctx.lineTo(w * 0.36, h * 0.22);
                ctx.lineTo(w * 0.78, h * 0.16);
                ctx.lineTo(w * 0.78, h * 0.66);
                ctx.stroke();
                // Top bar accent
                ctx.fillRect(w * 0.36, h * 0.21, w * 0.42, 2.2);
                // Sharp rectangular note heads
                ctx.fillRect(w * 0.19, h * 0.66, w * 0.20, h * 0.16);
                ctx.fillRect(w * 0.61, h * 0.60, w * 0.20, h * 0.16);
            } else if (root.name === "apps") {
                const s = w * 0.30;
                ctx.strokeRect(w * 0.14, h * 0.14, s, s);
                ctx.strokeRect(w * 0.56, h * 0.14, s, s);
                ctx.strokeRect(w * 0.14, h * 0.56, s, s);
                ctx.strokeRect(w * 0.56, h * 0.56, s, s);
            }
        }
    }
}
