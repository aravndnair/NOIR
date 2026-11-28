import QtQuick
import "../config"

Rectangle {
    id: root

    property bool elevated: false
    property bool active: false

    color: elevated ? Theme.bgSurface : Theme.bgPrimary
    radius: Theme.radiusSharp
    border.width: Theme.borderWidth
    border.color: active ? Theme.borderActive : Theme.borderSubtle

    Behavior on color {
        ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
    }

    Behavior on border.color {
        ColorAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
    }
}
