import QtQuick

Item {
    Image {
        id: marika
        source: Qt.resolvedUrl("../grace/marika-b.jpg")
        visible: false
        smooth: true
        mipmap: true
    }
    ShaderEffect {
        anchors.fill: parent
        property variant source: marika
        property vector2d resolution: Qt.vector2d(width, height)
        fragmentShader: Qt.resolvedUrl("../grace/amber.frag.qsb")
    }
}
