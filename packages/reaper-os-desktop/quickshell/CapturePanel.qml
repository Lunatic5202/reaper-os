// The capture panel (Super+Shift+S): take a region, a window or the whole
// screen, record a region or the screen, or pick a colour off the screen.
// Left and Right (or Tab) move, 1 to 6 pick straight away, Enter or a click picks, Esc closes. While a
// recording runs, the two record tiles become one "stop" tile.
// Pure QtQuick: Capture.qml wires it up, so it can be tested alone.
import QtQuick

FocusScope {
    id: p
    // Fonts and text size from Look.qml, through the window that holds
    // this; plain monospace when it is shown on its own.
    property string fontFamily: "monospace"
    property real fontScale: 1
    property string titleFamily: fontFamily
    property real titleScale: fontScale
    // Pixel fonts have no bold, and a made-up one smears them.
    property bool fontBold: true
    property string barDir: "/usr/share/reaper-os/bar"
    property bool canRecord: true      // wf-recorder is installed
    property bool recording: false
    property int recordSecs: 0
    property real reveal: 1
    property bool animate: true
    property int selected: 0
    signal chosen(string id)           // region | window | screen | record-region | record-screen | stop | colour
    signal closed()

    // Screen pixels per art pixel: 2, or with fractional scaling the nearest
    // whole number of real pixels (3 at 125%), so every pixel stays even.
    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    readonly property int pad: 6
    readonly property int tileW: 46
    readonly property int tileH: 40
    readonly property int gap: 4
    readonly property var items: recording
        ? [{ id: "region", name: "region", icon: "region" }, { id: "window", name: "window", icon: "window" },
           { id: "screen", name: "screen", icon: "screen" }, { id: "stop", name: "stop " + clock(recordSecs), icon: "rec" },
           { id: "colour", name: "colour", icon: "dropper" }]
        : [{ id: "region", name: "region", icon: "region" }, { id: "window", name: "window", icon: "window" },
           { id: "screen", name: "screen", icon: "screen" },
           { id: "record-region", name: "rec region", icon: "rec", off: !canRecord },
           { id: "record-screen", name: "rec screen", icon: "rec", off: !canRecord },
           { id: "colour", name: "colour", icon: "dropper" }]
    readonly property int artW: 2 * pad + 6 * tileW + 5 * gap
    readonly property int artH: pad + 12 + tileH + 14 + pad
    width: artW * k
    height: artH * k
    focus: true

    function clock(s) { return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }
    function move(d) { selected = (selected + d + items.length) % items.length }
    function choose(i) {
        const it = items[i]
        if (!it || it.off) return
        chosen(it.id)
    }
    onItemsChanged: selected = Math.min(selected, items.length - 1)
    readonly property string hint: {
        const it = items[selected] || {}
        if (it.off) return "recording needs wf-recorder"
        if (it.id === "region" || it.id === "record-region") return "drag over what to take; esc cancels"
        if (it.id === "window") return "the window you were in"
        if (it.id === "stop") return "saved to Videos, Recordings"
        if (it.id === "record-screen") return "the whole screen until you stop it"
        if (it.id === "colour") return "click a pixel; its hex is copied"
        return "print takes a region, shift print the screen"
    }

    Keys.onPressed: e => {
        if (e.key === Qt.Key_Right || e.key === Qt.Key_Tab || e.key === Qt.Key_L) { move(1); e.accepted = true }
        else if (e.key === Qt.Key_Left || e.key === Qt.Key_Backtab || e.key === Qt.Key_H) { move(-1); e.accepted = true }
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { choose(selected); e.accepted = true }
        else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_6) { const i = e.key - Qt.Key_1; if (i < items.length) { selected = i; choose(i) } e.accepted = true }
        else if (e.key === Qt.Key_Escape) { closed(); e.accepted = true }
    }

    transform: Translate { y: -Math.round((1 - p.reveal) * 6) * p.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: p.reveal; cell: p.k; axis: Qt.point(0.5, 0.2) }

    PixelFrame { k: p.k; fill: "#131217"; edge: "#5d534f" }
    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds }

    Text {
        x: p.pad * p.k; y: (p.pad - 1) * p.k
        text: p.recording ? "CAPTURE  ·  RECORDING " + p.clock(p.recordSecs) : "CAPTURE"
        color: p.recording ? "#c7582e" : "#87776d"
        font.family: p.fontFamily; font.pixelSize: Math.round(10 * p.fontScale); font.letterSpacing: 1
        renderType: Text.NativeRendering
    }

    property bool blink: true
    Timer { running: p.animate && p.recording && p.visible; repeat: true; interval: 500; onTriggered: p.blink = !p.blink }

    Repeater {
        model: p.items
        delegate: Item {
            id: tile
            required property var modelData
            required property int index
            readonly property bool sel: index === p.selected
            readonly property bool off: !!modelData.off
            objectName: "capture-" + modelData.id
            x: (p.pad + index * (p.tileW + p.gap)) * p.k
            y: (p.pad + 12) * p.k
            width: (modelData.id === "stop" ? 2 * p.tileW + p.gap : p.tileW) * p.k
            height: p.tileH * p.k

            PixelFrame {
                k: p.k
                fill: tile.sel ? "#24262d" : "#1b1b21"
                edge: tile.sel && !tile.off ? "#c7582e" : "#3a3a44"
            }
            Image {
                source: "file://" + p.barDir + "/" + tile.modelData.icon + ".png"
                smooth: false
                width: sourceSize.width * p.k * 2; height: sourceSize.height * p.k * 2
                x: Math.round((tile.width / p.k - sourceSize.width * 2) / 2) * p.k
                y: (6 + Math.round((14 - sourceSize.height * 2) / 2)) * p.k
                opacity: tile.off ? 0.3 : (tile.modelData.id === "stop" && !p.blink ? 0.45 : 1)
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: (p.tileH - 12) * p.k
                text: tile.modelData.name
                color: tile.off ? "#514741" : tile.sel ? "#ebcfb1" : "#87776d"
                font.family: p.fontFamily; font.pixelSize: Math.round(10 * p.fontScale)
                renderType: Text.NativeRendering
            }
            Text {  // the number key
                x: 6 * p.k; y: 5 * p.k
                text: String(tile.index + 1)
                color: "#514741"
                font.family: p.fontFamily; font.pixelSize: Math.round(9 * p.fontScale)
                renderType: Text.NativeRendering
            }
            HoverHandler { onHoveredChanged: if (hovered) p.selected = tile.index }
            TapHandler { onTapped: { p.selected = tile.index; p.choose(tile.index) } }
        }
    }

    Text {
        x: p.pad * p.k; y: (p.artH - p.pad - 10) * p.k
        text: p.hint
        color: "#5d534f"
        font.family: p.fontFamily; font.pixelSize: Math.round(10 * p.fontScale)
        renderType: Text.NativeRendering
    }
}
