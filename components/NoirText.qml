import QtQuick
import "../config"

Text {
    id: root

    // "body", "label", or "mono"
    property string variant: "body"
    property bool muted: false
    property bool highlight: false

    font.family: variant === "mono" ? Theme.fontMono : Theme.fontSans
    font.pixelSize: variant === "label" ? Theme.fontSizeXs : Theme.fontSizeMd
    font.letterSpacing: variant === "label" ? Theme.letterSpacingLabel : Theme.letterSpacingBody
    font.capitalization: variant === "label" ? Font.AllUppercase : Font.MixedCase

    color: highlight
        ? Theme.textHighlight
        : (muted || variant === "label" ? Theme.textSecondary : Theme.textPrimary)

    renderType: Text.NativeRendering
}
