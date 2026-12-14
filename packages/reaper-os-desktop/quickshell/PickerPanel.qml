// A search box over a list, shared by clipboard history (Super+V) and the
// emoji picker (Super+.). Type to narrow it, arrows or Tab to move, Enter or
// a click to pick, Esc to close. As a list (clipboard) Delete forgets the
// chosen row and "forget all" forgets every one; as a grid (emoji) arrows move
// in two directions. Pure QtQuick, fed by Clipboard.qml and Emoji.qml, so it
// can be tested without Quickshell. Two screen pixels to the art pixel.
import QtQuick

Item {
    id: p
    // Fonts and text size from Look.qml, through the window that holds
    // this; plain monospace when it is shown on its own.
    property string fontFamily: "monospace"
    property real fontScale: 1
    property string titleFamily: fontFamily
    property real titleScale: fontScale
    // Pixel fonts have no bold, and a made-up one smears them.
    property bool fontBold: true
    property string label: "clipboard"
    property string placeholder: "type to search"
    property string empty: "nothing here yet"
    // [{ text, hint }]: text is what's shown and searched; hint is searched too
    // and shown dim on the right (a list) or used as the name (a grid).
    property var items: []
    property bool grid: false
    property bool canForget: false
    property real reveal: 1
    property bool animate: true
    property alias query: input.text
    property int selected: 0

    signal picked(int index)       // an index into items
    signal forgot(int index)
    signal forgotAll()
    signal closed()

    // Screen pixels per art pixel: 2, or with fractional scaling the nearest
    // whole number of real pixels (3 at 125%), so every pixel stays even.
    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    readonly property int artW: grid ? 222 : 260
    readonly property int pad: 5
    readonly property int rowH: 13
    readonly property int cell: 18
    readonly property int cols: Math.floor((artW - 2 * pad) / cell)
    // Nothing kept yet: a short panel that says so, not a tall empty one.
    readonly property int shownRows: items.length === 0 ? 2 : grid ? 6 : 9
    readonly property int listH: grid ? shownRows * cell : shownRows * rowH
    readonly property int artH: pad + 24 + 4 + listH + 12 + pad
    width: artW * k
    height: artH * k

    // What matches, as indexes into items, best first: the name itself, then
    // names that start with what you typed, then a word in them that does
    // ("moon" before "moon cake" before "full moon" before "honeymoon").
    readonly property var rows: {
        const q = query.trim().toLowerCase()
        if (q.length === 0) return items.map((it, i) => i)
        const words = q.split(/\s+/)
        const found = []
        for (let i = 0; i < items.length; i++) {
            const it = items[i]
            const hay = ((it.text || "") + " " + (it.hint || "")).toLowerCase()
            if (!words.every(w => hay.indexOf(w) >= 0)) continue
            const name = (it.hint || it.text || "").toLowerCase()
            const score = name === q ? 0 : name.startsWith(q) ? 1 : (" " + name).indexOf(" " + words[0]) >= 0 ? 2 : 3
            found.push([score, i])
        }
        found.sort((a, b) => a[0] - b[0] || a[1] - b[1])
        return found.map(f => f[1])
    }
    onRowsChanged: selected = Math.min(selected, Math.max(0, rows.length - 1))
    onQueryChanged: selected = 0
    function move(dx, dy) {
        if (rows.length === 0) return
        const step = grid ? dx + dy * cols : dy
        selected = Math.max(0, Math.min(rows.length - 1, selected + step))
    }
    function pick() { if (rows.length > 0) picked(rows[selected]) }
    function reset() { input.text = ""; selected = 0; input.forceActiveFocus() }

    transform: Translate { y: -Math.round((1 - p.reveal) * 6) * p.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: p.reveal; cell: p.k; axis: Qt.point(0.5, 0.2) }

    PixelFrame { k: p.k; fill: "#131217"; edge: "#5d534f" }
    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds }

    // -- the search line --
    Text {
        x: p.pad * p.k; y: (p.pad + 1) * p.k
        text: p.label.toUpperCase()
        color: "#87776d"
        font.family: p.fontFamily; font.pixelSize: Math.round(10 * p.fontScale); font.letterSpacing: 1
        renderType: Text.NativeRendering
    }
    Rectangle {
        x: p.pad * p.k; y: (p.pad + 9) * p.k
        width: (p.artW - 2 * p.pad) * p.k; height: 14 * p.k
        color: "#0b0a0d"
        Rectangle { y: parent.height - p.k; width: parent.width; height: p.k; color: "#3b3533" }
        TextInput {
            id: input
            objectName: "input"
            x: 3 * p.k
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 6 * p.k
            focus: true
            color: "#ebcfb1"
            selectionColor: "#8f3c29"
            font.family: p.fontFamily; font.pixelSize: Math.round(14 * p.fontScale); font.bold: p.fontBold
            renderType: Text.NativeRendering
            cursorDelegate: Rectangle {
                width: 2 * p.k
                color: "#e8803f"
                property bool on: true
                visible: on
                Timer { running: p.animate && p.visible; repeat: true; interval: 530; onTriggered: parent.on = !parent.on }
            }
            Keys.onPressed: e => {
                const shift = e.modifiers & Qt.ShiftModifier
                if (e.key === Qt.Key_Down) { p.move(0, 1); e.accepted = true }
                else if (e.key === Qt.Key_Up) { p.move(0, -1); e.accepted = true }
                else if (p.grid && e.key === Qt.Key_Right && input.cursorPosition === input.text.length) { p.move(1, 0); e.accepted = true }
                else if (p.grid && e.key === Qt.Key_Left && input.cursorPosition === input.text.length && p.selected > 0) { p.move(-1, 0); e.accepted = true }
                else if (e.key === Qt.Key_Tab && !shift) { p.grid ? p.move(1, 0) : p.move(0, 1); e.accepted = true }
                else if (e.key === Qt.Key_Backtab) { p.grid ? p.move(-1, 0) : p.move(0, -1); e.accepted = true }
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { p.pick(); e.accepted = true }
                else if (e.key === Qt.Key_Escape) { p.closed(); e.accepted = true }
                else if (e.key === Qt.Key_Delete && p.canForget && p.rows.length > 0) { p.forgot(p.rows[p.selected]); e.accepted = true }
            }
        }
        Text {
            x: input.x; anchors.verticalCenter: parent.verticalCenter
            visible: input.text.length === 0
            text: p.placeholder
            color: "#514741"
            font: input.font
            renderType: Text.NativeRendering
        }
    }

    // -- the matches --
    Item {
        id: area
        x: p.pad * p.k; y: (p.pad + 24 + 4) * p.k
        width: (p.artW - 2 * p.pad) * p.k; height: p.listH * p.k
        clip: true

        Text {
            visible: p.rows.length === 0
            y: 4 * p.k
            text: p.items.length === 0 ? p.empty : "no match"
            color: "#5d534f"
            font.family: p.fontFamily; font.pixelSize: Math.round(11 * p.fontScale)
            renderType: Text.NativeRendering
        }

        // A list: one row each, the selected row lit with an ember edge.
        ListView {
            id: list
            objectName: "list"
            visible: !p.grid
            anchors.fill: parent
            model: p.grid ? [] : p.rows
            currentIndex: p.selected
            highlightMoveDuration: p.animate ? 90 : 0
            boundsBehavior: Flickable.StopAtBounds
            delegate: Item {
                required property int modelData
                required property int index
                readonly property var it: p.items[modelData] || ({})
                width: list.width; height: p.rowH * p.k
                Rectangle {
                    anchors.fill: parent
                    visible: index === p.selected
                    color: "#1f1c22"
                    Rectangle { width: p.k * 2; height: parent.height; color: "#c7582e" }
                }
                Text {
                    x: 5 * p.k
                    width: parent.width - 5 * p.k - hintText.width - 4 * p.k
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: (parent.it.text || "").replace(/\s+/g, " ")
                    elide: Text.ElideRight
                    color: index === p.selected ? "#f7e6cc" : "#ebcfb1"
                    font.family: p.fontFamily; font.pixelSize: Math.round(12 * p.fontScale)
                    renderType: Text.NativeRendering
                }
                Text {
                    id: hintText
                    anchors.right: parent.right; anchors.rightMargin: 2 * p.k
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: parent.it.hint || ""
                    color: "#87776d"
                    font.family: p.fontFamily; font.pixelSize: Math.round(10 * p.fontScale)
                    renderType: Text.NativeRendering
                }
                TapHandler { onTapped: { p.selected = index; p.pick() } }
            }
        }

        // A grid: a cell each, big glyphs.
        GridView {
            id: cells
            objectName: "grid"
            visible: p.grid
            anchors.fill: parent
            cellWidth: p.cell * p.k; cellHeight: p.cell * p.k
            model: p.grid ? p.rows : []
            currentIndex: p.selected
            boundsBehavior: Flickable.StopAtBounds
            delegate: Item {
                required property int modelData
                required property int index
                width: p.cell * p.k; height: p.cell * p.k
                Rectangle {
                    anchors.fill: parent; anchors.margins: p.k
                    visible: index === p.selected
                    color: "#1f1c22"
                    border.color: "#c7582e"; border.width: p.k
                }
                Text {
                    anchors.centerIn: parent
                    text: (p.items[modelData] || {}).text || ""
                    color: "#ebcfb1"   // only a font without colour emoji uses it
                    font.pixelSize: 20
                }
                TapHandler { onTapped: { p.selected = index; p.pick() } }
            }
        }
    }

    // -- the foot: the selected one's name (grid), or forget all (list) --
    Text {
        x: p.pad * p.k; y: (p.artH - p.pad - 10) * p.k
        height: 10 * p.k
        verticalAlignment: Text.AlignVCenter
        width: (p.artW - 2 * p.pad - 50) * p.k
        elide: Text.ElideRight
        text: p.grid ? (p.rows.length > 0 ? ((p.items[p.rows[p.selected]] || {}).hint || "") : "")
                     : (p.rows.length > 0 ? "enter copies" + (p.canForget ? ", delete forgets" : "") : "")
        color: "#5d534f"
        font.family: p.fontFamily; font.pixelSize: Math.round(10 * p.fontScale)
        renderType: Text.NativeRendering
    }
    Text {
        objectName: "forgetAll"
        anchors.right: parent.right; anchors.rightMargin: p.pad * p.k
        y: (p.artH - p.pad - 10) * p.k
        height: 10 * p.k
        verticalAlignment: Text.AlignVCenter
        visible: p.canForget && p.items.length > 0
        text: "forget all"
        color: fa.hovered ? "#dcb57e" : "#87776d"
        font.family: p.fontFamily; font.pixelSize: Math.round(10 * p.fontScale)
        renderType: Text.NativeRendering
        HoverHandler { id: fa }
        TapHandler { onTapped: p.forgotAll() }
    }
}
