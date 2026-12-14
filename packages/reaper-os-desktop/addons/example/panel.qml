// An example panel: what the moon is doing, and when it's next full and new.
// It opens over the desktop, centred; Esc or a click outside closes it.
//
// A panel gets the same things as bar.qml (fontFamily, fontScale, fontBold,
// pixel, colors, animate, and titleFamily for headings) and may have:
//   signal closeRequested()   closes the panel
// Its size is its implicitWidth and implicitHeight.
import QtQuick
import "moon.js" as Moon

Item {
    id: p
    property string fontFamily: "monospace"
    property string titleFamily: fontFamily
    property real fontScale: 1
    property bool fontBold: false
    property real pixel: 2
    property var colors: ({})
    signal closeRequested()

    readonly property date now: new Date()
    implicitWidth: 150 * pixel
    implicitHeight: col.height + 24 * pixel

    Rectangle {
        anchors.fill: parent
        color: p.colors.night || "#131217"
        border.width: p.pixel; border.color: p.colors.slate || "#2f3641"
    }
    Column {
        id: col
        x: 12 * p.pixel; y: 12 * p.pixel
        width: parent.width - 24 * p.pixel
        spacing: 4 * p.pixel
        Text {
            text: "The moon"
            color: p.colors.cream || "#ebcfb1"
            font.family: p.titleFamily; font.pixelSize: Math.round(18 * p.fontScale)
        }
        Repeater {
            model: [Moon.name(p.now) + ", " + Math.round(Moon.lit(p.now) * 100) + "% lit",
                    "full in " + Moon.daysTo(p.now, "full") + " days",
                    "new in " + Moon.daysTo(p.now, "new") + " days"]
            Text {
                required property string modelData
                text: modelData
                color: p.colors.bone || "#cdb89c"
                font.family: p.fontFamily; font.pixelSize: Math.round(12 * p.fontScale); font.bold: p.fontBold
            }
        }
        Text {
            text: "close"
            color: closeHover.hovered ? (p.colors.ember || "#e8803f") : (p.colors.ochre || "#bd8e59")
            font.family: p.fontFamily; font.pixelSize: Math.round(12 * p.fontScale); font.bold: p.fontBold
            HoverHandler { id: closeHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: p.closeRequested() }
        }
    }
}
