import QtQuick

// The CRT treatment is baked once by grace/render, separate from the clock.
Image {
    source: width <= 1920 && height <= 1080
        ? Qt.resolvedUrl("../grace/marika-1920.png")
        : Qt.resolvedUrl("../grace/marika-2560.png")
    fillMode: Image.PreserveAspectCrop
    smooth: true
}
