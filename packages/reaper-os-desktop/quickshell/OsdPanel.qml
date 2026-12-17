// The volume, microphone, brightness, keyboard light, airplane and touchpad popup: a small notched pixel panel with a glyph
// and a row of sixteen cells that fill with ember, rust past 100%. Pure
// QtQuick: Osd.qml shows it when the volume or brightness changes. It rises
// a few art pixels and dithers in (reveal), the embers fill or burn out one
// by one toward the new level, and the topmost lit one flickers.
import QtQuick

Item {
    id: osd
    // Fonts and text size from Look.qml, through the window that holds
    // this; plain monospace when it is shown on its own.
    property string fontFamily: "monospace"
    property real fontScale: 1
    property string titleFamily: fontFamily
    property real titleScale: fontScale
    // Pixel fonts have no bold, and a made-up one smears them.
    property bool fontBold: true
    property string kind: "volume"     // volume | brightness | keylight | mic | airplane | touchpad | rotation | caps | num
    // The microphone, airplane mode and the touchpad have no level, only
    // which way they went (muted: the touchpad is off).
    readonly property bool plain: kind === "mic" || kind === "airplane" || kind === "touchpad" || kind === "rotation" || kind === "caps" || kind === "num"
    property real value: 0.5           // 0..1.5
    property bool muted: false
    property string barDir: "/usr/share/reaper-os/bar"
    property real reveal: 1
    property bool animate: true

    // Screen pixels per art pixel: 2, or with fractional scaling the nearest
    // whole number of real pixels (3 at 125%), so every pixel stays even.
    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    readonly property int cells: 16
    // The fill chases the value, so a change reads as embers catching.
    property real shownValue: muted ? 0 : value
    Behavior on shownValue { enabled: osd.animate; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
    readonly property int lit: plain ? 0 : Math.round(Math.min(1, shownValue) * cells)
    property bool flick: false
    Timer { interval: 140; repeat: true; running: osd.animate && osd.visible && osd.lit > 0; onTriggered: osd.flick = Math.random() < 0.35 }

    transform: Translate { y: Math.round((1 - osd.reveal) * 4) * osd.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: osd.reveal; cell: osd.k; axis: Qt.point(0.4, 0) }
    width: (4 + 9 + 4 + cells * 4 + 3 + 22 + 4) * k
    height: 17 * k

    readonly property color ink: "#131217"
    readonly property color edge: "#5d534f"
    PixelFrame { k: osd.k; fill: osd.ink; edge: osd.edge }

    Image {
        x: 5 * osd.k; y: 5 * osd.k
        source: "file://" + osd.barDir + (osd.kind === "volume" ? "/speaker.png" : osd.kind === "mic" ? "/mic.png" : osd.kind === "airplane" ? "/plane.png" : osd.kind === "touchpad" ? "/pad.png" : osd.kind === "keylight" ? "/keys.png" : osd.kind === "rotation" ? "/turn.png" : osd.kind === "caps" || osd.kind === "num" ? "/caps.png" : "/sun.png")
        smooth: false
        width: sourceSize.width * osd.k; height: sourceSize.height * osd.k
        opacity: osd.muted !== (osd.kind === "airplane") ? 0.45 : 1
    }
    // The microphone has no level to show: just whether you can be heard.
    Text {
        objectName: "mic-state"
        visible: osd.plain
        x: (4 + 9 + 4) * osd.k
        anchors.verticalCenter: parent.verticalCenter
        text: osd.kind === "airplane" ? (osd.muted ? "airplane mode on" : "airplane mode off")
            : osd.kind === "touchpad" ? (osd.muted ? "touchpad off" : "touchpad on")
            : osd.kind === "rotation" ? (osd.muted ? "rotation locked" : "screen turns with you")
            : osd.kind === "caps" ? (osd.muted ? "caps lock off" : "CAPS LOCK ON")
            : osd.kind === "num" ? (osd.muted ? "num lock off" : "num lock on")
            : osd.muted ? "microphone muted" : "microphone on"
        color: osd.muted ? "#c7582e" : "#ebcfb1"
        font.family: osd.fontFamily; font.pixelSize: Math.round(12 * osd.fontScale); font.bold: osd.fontBold
        renderType: Text.NativeRendering
    }
    Row {
        visible: !osd.plain
        x: (4 + 9 + 4) * osd.k
        y: 6 * osd.k
        spacing: osd.k
        Repeater {
            model: osd.cells
            Rectangle {
                required property int index
                readonly property bool on: index < osd.lit
                width: 3 * osd.k; height: 5 * osd.k
                readonly property bool tip: on && index === osd.lit - 1
                color: !on ? "#24262d" : tip && osd.flick ? "#f7e6cc" : (index >= osd.cells - 3 || tip) ? "#f6b46a" : "#e8803f"
                Rectangle {   // a darker foot on each cell, so they read as embers, not stripes
                    y: parent.height - osd.k; width: parent.width; height: osd.k
                    color: parent.on ? "#c7582e" : "#1b1b21"
                }
            }
        }
    }
    Text {
        visible: !osd.plain
        anchors.right: parent.right; anchors.rightMargin: 5 * osd.k
        anchors.verticalCenter: parent.verticalCenter
        text: osd.muted ? "mute" : Math.round(osd.value * 100)
        color: osd.muted ? "#c7582e" : osd.value > 1 ? "#e8803f" : "#ebcfb1"
        font.family: osd.fontFamily; font.pixelSize: Math.round(12 * osd.fontScale); font.bold: osd.fontBold
        renderType: Text.NativeRendering
    }
}
