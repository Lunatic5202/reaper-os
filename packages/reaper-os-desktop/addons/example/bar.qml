// An example bar widget: the moon's phase drawn in pixels, and how much of
// it is lit. Copy this folder (reaper-addon new NAME) and change it.
//
// The bar gives an add-on these, when it declares them:
//   fontFamily, fontScale, fontBold   the font and text size Settings > Look picked
//   pixel        screen pixels per art pixel (draw on this grid to stay crisp)
//   barHeight    the bar's height in screen pixels
//   colors      the desktop's colours by name: ink, night, stone, slate, dim,
//                bone, cream, ochre, rust, ember
//   animate      false when motion is reduced: hold still
// and listens for this, if it has it:
//   signal panelRequested()   opens or closes this add-on's panel.qml
import QtQuick
import "moon.js" as Moon

Item {
    id: w
    property string fontFamily: "monospace"
    property real fontScale: 1
    property bool fontBold: false
    property real pixel: 2
    property int barHeight: 32
    property var colors: ({})
    property bool animate: true
    signal panelRequested()

    property date now: new Date()
    Timer { interval: 600000; running: true; repeat: true; onTriggered: w.now = new Date() }
    readonly property real lit: Moon.lit(now)
    readonly property bool waxing: Moon.age(now) < 14.765

    implicitWidth: row.width
    implicitHeight: barHeight

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3 * w.pixel
        // The moon on a 7 by 7 grid: a disc, lit from the right while it waxes.
        Item {
            width: 7 * w.pixel; height: 7 * w.pixel
            anchors.verticalCenter: parent.verticalCenter
            Repeater {
                model: 49
                Rectangle {
                    required property int index
                    readonly property int cx: index % 7
                    readonly property int cy: Math.floor(index / 7)
                    readonly property real dx: cx - 3
                    readonly property real dy: cy - 3
                    readonly property bool inside: dx * dx + dy * dy <= 10
                    // Where the shadow's edge falls across this row, -1 (left) .. 1 (right).
                    readonly property real across: dx / Math.max(1, Math.sqrt(Math.max(0, 10 - dy * dy)))
                    readonly property bool bright: w.waxing ? across > 1 - 2 * w.lit : across < 2 * w.lit - 1
                    visible: inside
                    x: cx * w.pixel; y: cy * w.pixel
                    width: w.pixel; height: w.pixel
                    color: bright ? (w.colors.cream || "#ebcfb1") : (w.colors.stone || "#3b3533")
                }
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(w.lit * 100) + "%"
            color: hover.hovered ? (w.colors.cream || "#ebcfb1") : (w.colors.dim || "#ab9a8c")
            font.family: w.fontFamily; font.pixelSize: Math.round(11 * w.fontScale); font.bold: w.fontBold
            renderType: Text.NativeRendering
        }
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: w.panelRequested() }
}
