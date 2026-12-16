pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    readonly property FileView themeFile: FileView {
        path: Quickshell.env("HOME") + "/.local/state/noir/theme"
        watchChanges: true
        onFileChanged: reload()
    }
    readonly property string selection: themeFile.text().trim()
    readonly property bool grace: selection.startsWith("grace ")
    readonly property bool muted: selection.endsWith(" off")

    readonly property color obsidian:   grace ? "#090502" : "#080808" // Primary matte surface
    readonly property color graphite:   grace ? "#241006" : "#171717" // Elevated / hover surface
    readonly property color charcoal:   grace ? "#754218" : "#343434" // Borders and hairline dividers
    readonly property color midGrey:    grace ? "#cd924d" : "#777777" // Secondary / muted labels
    readonly property color ivory:      grace ? "#ffca78" : "#E8E8E5" // Primary text and icons
    readonly property color pureWhite:  grace ? "#fff1c2" : "#FFFFFF" // Active highlight

    // Semantic aliases
    readonly property color bgPrimary:     obsidian
    readonly property color bgSurface:     graphite
    readonly property color borderSubtle:  charcoal
    readonly property color borderActive:  ivory
    readonly property color textPrimary:   ivory
    readonly property color textSecondary: midGrey
    readonly property color textHighlight: pureWhite

    // 2. Typography (using your installed Noto fonts)
    readonly property string fontSans: "Noto Sans"
    readonly property string fontMono: "Noto Sans Mono"

    readonly property int fontSizeXs: 10
    readonly property int fontSizeSm: 11
    readonly property int fontSizeMd: 13
    readonly property int fontSizeLg: 16
    readonly property int fontSizeXl: 22

    readonly property real letterSpacingLabel: 1.5
    readonly property real letterSpacingBody:  0.2

    // 3. Spacing (4px grid)
    readonly property int spaceXs: 4
    readonly property int spaceSm: 8
    readonly property int spaceMd: 12
    readonly property int spaceLg: 16
    readonly property int spaceXl: 24

    // 4. Sharp Geometry & Borders
    readonly property int radiusSharp: 0
    readonly property int radiusMicro: 2
    readonly property int borderWidth: 1

    // 5. Engineered Animation Timings (ms)
    readonly property int animFast:   120
    readonly property int animNormal: 220
    readonly property int animSlow:   340
}
