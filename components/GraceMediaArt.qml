import QtQuick

Item {
    id: cover
    required property url album
    property bool showAlbum: false
    onAlbumChanged: showAlbum = false
    Image {
        anchors.fill: parent
        source: Qt.resolvedUrl("../grace/midra.png")
        smooth: false
        visible: !albumImage.visible
    }
    Image {
        id: albumImage
        anchors.fill: parent
        source: cover.album
        asynchronous: true
        visible: cover.showAlbum && status === Image.Ready
        fillMode: Image.PreserveAspectCrop
        clip: true
    }
    MouseArea {
        anchors.fill: parent
        enabled: albumImage.status === Image.Ready
        cursorShape: Qt.PointingHandCursor
        onClicked: cover.showAlbum = !cover.showAlbum
    }
}
