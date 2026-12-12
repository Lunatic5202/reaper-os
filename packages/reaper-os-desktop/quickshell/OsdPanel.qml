// The volume and brightness popup: a small notched pixel panel with a glyph
// and a row of sixteen cells that fill with ember, rust past 100%. Pure
// QtQuick: Osd.qml shows it when the volume or brightness changes.
import QtQuick

Item {
    id: osd
    property string kind: "volume"     // volume | brightness
    property real value: 0.5           // 0..1.5
    property bool muted: false
    property string barDir: "/usr/share/reaper-os/bar"

    readonly property int k: 2
    readonly property int cells: 16
    readonly property int lit: muted ? 0 : Math.round(Math.min(1, value) * cells)
    width: (4 + 9 + 4 + cells * 4 + 3 + 22 + 4) * k
    height: 17 * k

    readonly property color ink: "#131217"
    readonly property color edge: "#5d534f"
    Rectangle { x: osd.k; y: osd.k; width: parent.width - 2 * osd.k; height: parent.height - 2 * osd.k; color: osd.ink }
    Rectangle { x: osd.k; y: 0; width: parent.width - 2 * osd.k; height: osd.k; color: osd.edge }
    Rectangle { x: osd.k; y: parent.height - osd.k; width: parent.width - 2 * osd.k; height: osd.k; color: osd.edge }
    Rectangle { x: 0; y: osd.k; width: osd.k; height: parent.height - 2 * osd.k; color: osd.edge }
    Rectangle { x: parent.width - osd.k; y: osd.k; width: osd.k; height: parent.height - 2 * osd.k; color: osd.edge }
    Rectangle { x: 2 * osd.k; y: osd.k; width: parent.width - 4 * osd.k; height: osd.k; color: "#24262d" }

    Image {
        x: 5 * osd.k; y: 5 * osd.k
        source: "file://" + osd.barDir + (osd.kind === "volume" ? "/speaker.png" : "/sun.png")
        smooth: false
        width: sourceSize.width * osd.k; height: sourceSize.height * osd.k
        opacity: osd.muted ? 0.45 : 1
    }
    Row {
        x: (4 + 9 + 4) * osd.k
        y: 6 * osd.k
        spacing: osd.k
        Repeater {
            model: osd.cells
            Rectangle {
                required property int index
                readonly property bool on: index < osd.lit
                width: 3 * osd.k; height: 5 * osd.k
                color: on ? (index >= osd.cells - 3 ? "#f6b46a" : "#e8803f") : "#24262d"
                Rectangle {   // a darker foot on each cell, so they read as embers, not stripes
                    y: parent.height - osd.k; width: parent.width; height: osd.k
                    color: parent.on ? "#c7582e" : "#1b1b21"
                }
            }
        }
    }
    Text {
        anchors.right: parent.right; anchors.rightMargin: 5 * osd.k
        anchors.verticalCenter: parent.verticalCenter
        text: osd.muted ? "mute" : Math.round(osd.value * 100)
        color: osd.muted ? "#c7582e" : osd.value > 1 ? "#e8803f" : "#ebcfb1"
        font.family: "monospace"; font.pixelSize: 12; font.bold: true
        renderType: Text.NativeRendering
    }
}
