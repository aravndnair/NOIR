import Quickshell
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../config"
import "../components"
import "../services"

PanelWindow {
    id: islandWindow

    property bool expanded: false
    property string activeTab: "media"
    readonly property bool hasMedia: MediaService.hasPlayer && MediaService.title.length > 0
    readonly property bool showOsd: OsdService.active && !expanded
    readonly property bool showNotif: NotificationService.popupVisible && !expanded && !showOsd

    anchors.top: true
    margins.top: 8
    exclusiveZone: 0

    implicitWidth: 440
    implicitHeight: 340
    color: "transparent"

    mask: Region {
        item: container
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    NoirSurface {
        id: container
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        clip: true

        active: islandHover.hovered || islandWindow.expanded || islandWindow.showOsd || islandWindow.showNotif

        readonly property int compactWidth: islandWindow.hasMedia ? 330 : 230
        readonly property int alertsHeight: NotificationService.count > 0
            ? Math.min(300, 94 + NotificationService.count * 58)
            : 148
        readonly property int mediaHeight: islandWindow.hasMedia ? (Theme.grace ? 230 : 198) : 150

        width: islandWindow.expanded
            ? 400
            : (islandWindow.showNotif
                ? 380
                : (islandWindow.showOsd ? 280 : (islandHover.hovered ? compactWidth + 16 : compactWidth)))

        height: islandWindow.expanded
            ? (islandWindow.activeTab === "alerts" ? alertsHeight : mediaHeight)
            : (islandWindow.showNotif
                ? 86
                : (islandWindow.showOsd ? 36 : (islandHover.hovered ? 34 : 32)))

        scale: backgroundClick.pressed ? 0.985 : 1.0

        Behavior on width {
            SpringAnimation { spring: 4.2; damping: 0.30; epsilon: 0.25 }
        }

        Behavior on height {
            SpringAnimation { spring: 4.2; damping: 0.30; epsilon: 0.25 }
        }

        Behavior on scale {
            SpringAnimation { spring: 6.0; damping: 0.35; epsilon: 0.002 }
        }

        HoverHandler {
            id: islandHover
        }

        MouseArea {
            id: backgroundClick
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (islandWindow.showNotif) {
                    NotificationService.dismissActive();
                } else {
                    islandWindow.expanded = !islandWindow.expanded;
                }
            }
        }

        // Notification popup overlay
        ColumnLayout {
            id: notifOverlay
            anchors.fill: parent
            anchors.margins: Theme.spaceMd
            spacing: 4
            opacity: islandWindow.showNotif ? 1.0 : 0.0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceSm

                Rectangle {
                    width: 5; height: 5
                    radius: Theme.radiusSharp
                    color: Theme.pureWhite
                }

                NoirText {
                    text: (Theme.grace ? "TWO FINGERS  ·  " : "") + (NotificationService.activeNotif ? NotificationService.activeNotif.app : "SYSTEM")
                    variant: "label"
                    highlight: true
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                Item {
                    Layout.preferredWidth: 18
                    Layout.preferredHeight: 18

                    NoirText {
                        anchors.centerIn: parent
                        text: "×"
                        variant: "mono"
                        highlight: closeNotifMouse.containsMouse
                        muted: !closeNotifMouse.containsMouse
                    }

                    MouseArea {
                        id: closeNotifMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: NotificationService.dismissActive()
                    }
                }
            }

            NoirText {
                text: NotificationService.activeNotif ? NotificationService.activeNotif.summary : ""
                variant: "body"
                highlight: true
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            NoirText {
                text: NotificationService.activeNotif ? NotificationService.activeNotif.body : ""
                variant: "body"
                font.pixelSize: Theme.fontSizeSm
                muted: true
                elide: Text.ElideRight
                Layout.fillWidth: true
                visible: text.length > 0
            }
        }

        // Volume HUD overlay
        Item {
            id: osdBar
            anchors.fill: parent
            opacity: islandWindow.showOsd ? 1.0 : 0.0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.spaceMd
                anchors.rightMargin: Theme.spaceMd
                spacing: Theme.spaceMd

                NoirText {
                    text: OsdService.muted ? "MUTED" : "VOL"
                    variant: "label"
                    highlight: !OsdService.muted
                    Layout.preferredWidth: 42
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 4

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radiusSharp
                        color: Theme.charcoal
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        radius: Theme.radiusSharp
                        color: OsdService.muted ? Theme.midGrey : Theme.pureWhite
                        width: Math.round(parent.width * (OsdService.muted ? 0 : OsdService.volume))

                        Behavior on width {
                            SpringAnimation { spring: 5.5; damping: 0.35; epsilon: 0.5 }
                        }
                    }
                }

                NoirText {
                    text: OsdService.muted ? "0%" : (OsdService.volumePercent + "%")
                    variant: "mono"
                    muted: OsdService.muted
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 36
                }
            }
        }

        // Top compact bar
        Item {
            id: headerBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 32
            opacity: (islandWindow.showOsd || islandWindow.showNotif) ? 0.0 : 1.0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.spaceMd
                anchors.rightMargin: Theme.spaceMd
                spacing: Theme.spaceSm

                Rectangle {
                    width: 5
                    height: 5
                    radius: Theme.radiusSharp
                    color: MediaService.isPlaying ? Theme.pureWhite : Theme.ivory
                }

                NoirText {
                    text: (!islandWindow.expanded && islandWindow.hasMedia) ? MediaService.title : (Theme.grace ? "GRACE" : "NOIR")
                    variant: (!islandWindow.expanded && islandWindow.hasMedia) ? "body" : "label"
                    highlight: true
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                AudioBars {
                    visible: !islandWindow.expanded && (islandWindow.hasMedia || VisualizerService.active)
                    barCount: 6
                    barWidth: 2
                    barSpacing: 2
                    maxHeight: 14
                    activeColor: Theme.pureWhite
                }

                // Compact unread alert badge
                NoirSurface {
                    visible: !islandWindow.expanded && NotificationService.count > 0
                    elevated: true
                    Layout.preferredHeight: 16
                    Layout.preferredWidth: badgeTxt.implicitWidth + 8

                    NoirText {
                        id: badgeTxt
                        anchors.centerIn: parent
                        text: NotificationService.count.toString()
                        variant: "mono"
                        font.pixelSize: 10
                        highlight: true
                    }
                }

                NoirText {
                    text: Qt.formatDateTime(clock.date, "ddd dd MMM").toUpperCase()
                    variant: "label"
                    opacity: islandWindow.expanded ? 1.0 : 0.0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
                    }
                }

                Rectangle {
                    width: Theme.borderWidth
                    height: 12
                    color: Theme.borderSubtle
                }

                NoirText {
                    text: Qt.formatDateTime(clock.date, "HH:mm")
                    variant: "mono"
                }
            }
        }

        // Expanded content area
        ColumnLayout {
            id: expandedContent
            anchors.top: headerBar.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: Theme.spaceMd
            anchors.rightMargin: Theme.spaceMd
            anchors.bottomMargin: Theme.spaceMd
            spacing: Theme.spaceSm

            opacity: islandWindow.expanded ? 1.0 : 0.0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }

            transform: Translate {
                y: islandWindow.expanded ? 0 : -8
                Behavior on y {
                    SpringAnimation { spring: 4.2; damping: 0.32; epsilon: 0.25 }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: Theme.borderWidth
                color: Theme.borderSubtle
            }

            // Tab bar: MEDIA | ALERTS (N) ... CLEAR
            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spaceXs

                NoirSurface {
                    Layout.preferredHeight: 22
                    Layout.preferredWidth: mediaTabTxt.implicitWidth + 16
                    elevated: islandWindow.activeTab === "media" || mediaTabMouse.containsMouse
                    active: islandWindow.activeTab === "media"

                    NoirText {
                        id: mediaTabTxt
                        anchors.centerIn: parent
                        text: Theme.grace ? "MIDRA" : "MEDIA"
                        variant: "label"
                        highlight: islandWindow.activeTab === "media"
                        muted: islandWindow.activeTab !== "media"
                    }

                    MouseArea {
                        id: mediaTabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: islandWindow.activeTab = "media"
                    }
                }

                NoirSurface {
                    Layout.preferredHeight: 22
                    Layout.preferredWidth: alertsTabTxt.implicitWidth + 16
                    elevated: islandWindow.activeTab === "alerts" || alertsTabMouse.containsMouse
                    active: islandWindow.activeTab === "alerts"

                    NoirText {
                        id: alertsTabTxt
                        anchors.centerIn: parent
                        text: NotificationService.count > 0
                            ? ("ALERTS (" + NotificationService.count + ")")
                            : "ALERTS"
                        variant: "label"
                        highlight: islandWindow.activeTab === "alerts"
                        muted: islandWindow.activeTab !== "alerts"
                    }

                    MouseArea {
                        id: alertsTabMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: islandWindow.activeTab = "alerts"
                    }
                }

                Item { Layout.fillWidth: true }

                NoirSurface {
                    visible: islandWindow.activeTab === "alerts" && NotificationService.count > 0
                    Layout.preferredHeight: 22
                    Layout.preferredWidth: clearTxt.implicitWidth + 14
                    elevated: clearMouse.containsMouse
                    active: clearMouse.containsMouse

                    NoirText {
                        id: clearTxt
                        anchors.centerIn: parent
                        text: "CLEAR"
                        variant: "label"
                        highlight: clearMouse.containsMouse
                        muted: !clearMouse.containsMouse
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: NotificationService.clearHistory()
                    }
                }
            }

            // MEDIA TAB
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Theme.spaceSm
                visible: islandWindow.activeTab === "media"

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: Theme.spaceXs
                    spacing: Theme.spaceMd
                    visible: islandWindow.hasMedia

                    GraceMediaArt {
                        visible: Theme.grace
                        Layout.preferredWidth: 88
                        Layout.preferredHeight: 88
                        album: Theme.grace ? (MediaService.artUrl || "") : ""
                    }

                    NoirSurface {
                        visible: !Theme.grace
                        Layout.preferredWidth: 56
                        Layout.preferredHeight: 56
                        elevated: true
                        clip: true

                        Image {
                            id: artImage
                            anchors.fill: parent
                            anchors.margins: 1
                            source: Theme.grace ? "" : MediaService.artUrl
                            fillMode: Image.PreserveAspectCrop
                            visible: false
                        }

                        MultiEffect {
                            anchors.fill: artImage
                            source: artImage
                            saturation: -1.0
                            contrast: 0.15
                            visible: artImage.status === Image.Ready
                        }

                        NoirText {
                            anchors.centerIn: parent
                            text: Theme.grace ? "GRACE" : "NOIR"
                            variant: "label"
                            visible: artImage.status !== Image.Ready
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        NoirText {
                            text: MediaService.title
                            variant: "body"
                            highlight: true
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        NoirText {
                            text: MediaService.artist
                            variant: "label"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    RowLayout {
                        spacing: Theme.spaceXs

                        Repeater {
                            model: [
                                { glyph: "«", action: "prev" },
                                { glyph: MediaService.isPlaying ? "❚❚" : "▶", action: "toggle" },
                                { glyph: "»", action: "next" }
                            ]

                            NoirSurface {
                                required property var modelData
                                Layout.preferredWidth: 30
                                Layout.preferredHeight: 30
                                elevated: btnArea.containsMouse
                                active: btnArea.containsMouse
                                scale: btnArea.pressed ? 0.92 : 1.0

                                Behavior on scale {
                                    SpringAnimation { spring: 7.0; damping: 0.35; epsilon: 0.005 }
                                }

                                NoirText {
                                    anchors.centerIn: parent
                                    text: modelData.glyph
                                    variant: "mono"
                                    highlight: btnArea.containsMouse
                                }

                                MouseArea {
                                    id: btnArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.action === "prev") MediaService.previous();
                                        else if (modelData.action === "toggle") MediaService.toggle();
                                        else if (modelData.action === "next") MediaService.next();
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    Layout.topMargin: Theme.spaceXs
                    visible: islandWindow.hasMedia

                    AudioBars {
                        anchors.centerIn: parent
                        barCount: 16
                        barWidth: 16
                        barSpacing: 6
                        maxHeight: 26
                        activeColor: Theme.ivory
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: !islandWindow.hasMedia

                    Image {
                        visible: Theme.grace
                        Layout.preferredWidth: 52
                        Layout.preferredHeight: 52
                        source: Theme.grace ? Qt.resolvedUrl("../grace/midra.png") : ""
                    }
                    ColumnLayout {
                        spacing: 2
                        NoirText {
                            text: Theme.grace ? "MIDRA" : "DYNAMIC ISLAND"
                            variant: "label"
                        }
                        NoirText {
                            text: "No active media playing"
                            variant: "body"
                            muted: true
                        }
                    }

                    Item { Layout.fillWidth: true }

                    NoirText {
                        text: "IDLE"
                        variant: "mono"
                        muted: true
                    }
                }
            }

            // ALERTS TAB
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: islandWindow.activeTab === "alerts"

                RowLayout {
                    anchors.fill: parent
                    visible: NotificationService.count === 0

                    ColumnLayout {
                        spacing: 2
                        NoirText {
                            text: "NOTIFICATIONS"
                            variant: "label"
                        }
                        NoirText {
                            text: "All caught up"
                            variant: "body"
                            muted: true
                        }
                    }

                    Item { Layout.fillWidth: true }

                    NoirText {
                        text: "0"
                        variant: "mono"
                        muted: true
                    }
                }

                ListView {
                    anchors.fill: parent
                    visible: NotificationService.count > 0
                    clip: true
                    spacing: Theme.spaceXs
                    model: NotificationService.history

                    delegate: NoirSurface {
                        required property var modelData
                        required property int index
                        width: ListView.view.width
                        height: 50
                        elevated: true

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.spaceSm
                            anchors.rightMargin: Theme.spaceSm
                            anchors.topMargin: 5
                            anchors.bottomMargin: 5
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Theme.spaceSm

                                NoirText {
                                    text: modelData.app
                                    variant: "label"
                                    highlight: true
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                NoirText {
                                    text: modelData.time || ""
                                    variant: "mono"
                                    font.pixelSize: 10
                                    muted: true
                                }

                                Item {
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16

                                    NoirText {
                                        anchors.centerIn: parent
                                        text: "×"
                                        variant: "mono"
                                        highlight: rmMouse.containsMouse
                                        muted: !rmMouse.containsMouse
                                    }

                                    MouseArea {
                                        id: rmMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: NotificationService.removeHistoryItem(index)
                                    }
                                }
                            }

                            NoirText {
                                text: modelData.body && modelData.body.length > 0
                                    ? (modelData.summary + " — " + modelData.body)
                                    : modelData.summary
                                variant: "body"
                                font.pixelSize: Theme.fontSizeSm
                                muted: false
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }
        }
    }
}
