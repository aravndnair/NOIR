import QtQuick
import "../config"

Item {
    id: root

    // "cpu", "ram", "gpu", "nvme"
    property string name: "cpu"
    property color iconColor: Theme.ivory

    width: 14
    height: 14

    // CPU: chip square with pins
    Item {
        anchors.fill: parent
        visible: root.name === "cpu"

        Rectangle {
            anchors.centerIn: parent
            width: 8; height: 8
            color: "transparent"
            border.width: 1
            border.color: root.iconColor
        }
        Rectangle {
            anchors.centerIn: parent
            width: 2; height: 2
            color: root.iconColor
        }
        // Top & bottom pins
        Rectangle { x: 4; y: 0; width: 1; height: 2; color: root.iconColor }
        Rectangle { x: 9; y: 0; width: 1; height: 2; color: root.iconColor }
        Rectangle { x: 4; y: 12; width: 1; height: 2; color: root.iconColor }
        Rectangle { x: 9; y: 12; width: 1; height: 2; color: root.iconColor }
        // Left & right pins
        Rectangle { x: 0; y: 4; width: 2; height: 1; color: root.iconColor }
        Rectangle { x: 0; y: 9; width: 2; height: 1; color: root.iconColor }
        Rectangle { x: 12; y: 4; width: 2; height: 1; color: root.iconColor }
        Rectangle { x: 12; y: 9; width: 2; height: 1; color: root.iconColor }
    }

    // RAM: horizontal memory module with 3 chips + bottom contacts
    Item {
        anchors.fill: parent
        visible: root.name === "ram"

        Rectangle {
            x: 0; y: 3; width: 14; height: 7
            color: "transparent"
            border.width: 1
            border.color: root.iconColor
        }
        Rectangle { x: 3; y: 5; width: 2; height: 3; color: root.iconColor }
        Rectangle { x: 6; y: 5; width: 2; height: 3; color: root.iconColor }
        Rectangle { x: 9; y: 5; width: 2; height: 3; color: root.iconColor }
        Rectangle { x: 2; y: 11; width: 2; height: 1; color: root.iconColor }
        Rectangle { x: 6; y: 11; width: 2; height: 1; color: root.iconColor }
        Rectangle { x: 10; y: 11; width: 2; height: 1; color: root.iconColor }
    }

    // GPU: graphics card frame with fan ring
    Item {
        anchors.fill: parent
        visible: root.name === "gpu"

        Rectangle {
            x: 1; y: 3; width: 12; height: 8
            color: "transparent"
            border.width: 1
            border.color: root.iconColor
        }
        Rectangle {
            x: 0; y: 2; width: 1; height: 10
            color: root.iconColor
        }
        Rectangle {
            x: 4; y: 5; width: 4; height: 4
            color: "transparent"
            border.width: 1
            border.color: root.iconColor
        }
        Rectangle { x: 10; y: 5; width: 1; height: 4; color: root.iconColor }
    }

    // NVMe: sleek drive silhouette with status indicator
    Item {
        anchors.fill: parent
        visible: root.name === "nvme"

        Rectangle {
            x: 1; y: 3; width: 12; height: 8
            color: "transparent"
            border.width: 1
            border.color: root.iconColor
        }
        Rectangle { x: 3; y: 6; width: 5; height: 1; color: root.iconColor }
        Rectangle { x: 10; y: 6; width: 1; height: 2; color: root.iconColor }
    }
}
