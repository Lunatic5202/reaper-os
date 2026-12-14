// The overview (Super+Tab): every workspace as a small screen, with its
// windows drawn where they sit. Arrows or Tab move between windows, Up and
// Down between workspaces, Enter or a click goes to the window, Delete closes
// it, 1 to 9 go to a workspace, a click on an empty part of a workspace goes
// there, Esc closes. Pure QtQuick: Overview.qml feeds it (and a live picture
// of each window through `thumb`), so it can be tested without Quickshell.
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
    // [{ title, cls, ws, x, y, w, h, focused }]: x..h are fractions of the
    // screen, or -1 when Hyprland didn't say (then they're laid out in a grid).
    property var windows: []
    property int activeWorkspace: 1
    property int workspaceCount: 5
    property real screenAspect: 16 / 9
    property real availableWidth: 1280
    property Component thumb: null      // given `win` and `index`; null draws a title card
    property real reveal: 1
    property bool animate: true
    property int selected: 0
    signal windowChosen(int index)
    signal windowClosed(int index)
    signal workspaceChosen(int id)
    signal closed()

    // Screen pixels per art pixel: 2, or with fractional scaling the nearest
    // whole number of real pixels (3 at 125%), so every pixel stays even.
    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    readonly property int pad: 7
    readonly property int gap: 6
    readonly property int count: Math.max(workspaceCount, ...windows.map(w => w.ws > 0 ? w.ws : 0))
    readonly property int perRow: Math.min(5, count)
    readonly property int rowsN: Math.ceil(count / perRow)
    readonly property int cardW: Math.max(60, Math.min(150, Math.floor((availableWidth / k - 2 * pad - (perRow - 1) * gap) / perRow)))
    readonly property int cardH: Math.round(cardW / screenAspect)
    readonly property int artW: 2 * pad + perRow * cardW + (perRow - 1) * gap
    readonly property int artH: pad + 11 + rowsN * (cardH + 12) + (rowsN - 1) * (gap - 4) + 12 + pad
    width: artW * k
    height: artH * k
    focus: true

    // The windows in the order arrows walk them: by workspace, then left to right.
    readonly property var order: {
        const ix = windows.map((w, i) => i).filter(i => windows[i].ws > 0)
        ix.sort((a, b) => windows[a].ws - windows[b].ws || windows[a].x - windows[b].x || windows[a].y - windows[b].y)
        return ix
    }
    readonly property int current: order.length > 0 ? order[Math.min(selected, order.length - 1)] : -1
    function startAtFocused() {
        const f = order.findIndex(i => windows[i].focused)
        selected = f >= 0 ? f : 0
    }
    function move(d) { if (order.length > 0) selected = (selected + d + order.length) % order.length }
    function moveWorkspace(d) {
        if (current < 0) return
        const ws = windows[current].ws
        const want = d > 0 ? order.findIndex(i => windows[i].ws > ws) : (() => {
            let last = -1
            for (let j = 0; j < order.length; j++) if (windows[order[j]].ws < ws) last = j
            if (last < 0) return -1
            const w0 = windows[order[last]].ws
            return order.findIndex(i => windows[i].ws === w0)
        })()
        if (want >= 0) selected = want
    }

    Keys.onPressed: e => {
        if (e.key === Qt.Key_Right || (e.key === Qt.Key_Tab && !(e.modifiers & Qt.ShiftModifier))) { move(1); e.accepted = true }
        else if (e.key === Qt.Key_Left || e.key === Qt.Key_Backtab) { move(-1); e.accepted = true }
        else if (e.key === Qt.Key_Down) { moveWorkspace(1); e.accepted = true }
        else if (e.key === Qt.Key_Up) { moveWorkspace(-1); e.accepted = true }
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { if (current >= 0) windowChosen(current); e.accepted = true }
        else if (e.key === Qt.Key_Delete) { if (current >= 0) windowClosed(current); e.accepted = true }
        else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) { workspaceChosen(e.key - Qt.Key_0); e.accepted = true }
        else if (e.key === Qt.Key_Escape) { closed(); e.accepted = true }
    }

    transform: Translate { y: -Math.round((1 - p.reveal) * 6) * p.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: p.reveal; cell: p.k; axis: Qt.point(0.5, 0.2) }

    PixelFrame { k: p.k; fill: "#131217"; edge: "#5d534f" }
    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds }

    Text {
        x: p.pad * p.k; y: (p.pad - 1) * p.k
        text: "WINDOWS"
        color: "#87776d"
        font.family: p.fontFamily; font.pixelSize: Math.round(10 * p.fontScale); font.letterSpacing: 1
        renderType: Text.NativeRendering
    }

    Repeater {
        model: p.count
        delegate: Item {
            id: card
            required property int index
            readonly property int ws: index + 1
            readonly property var mine: p.windows.map((w, i) => i).filter(i => p.windows[i].ws === card.ws)
            objectName: "workspace-" + ws
            x: (p.pad + (index % p.perRow) * (p.cardW + p.gap)) * p.k
            y: (p.pad + 11 + Math.floor(index / p.perRow) * (p.cardH + 12 + p.gap - 4)) * p.k
            width: p.cardW * p.k
            height: (p.cardH + 10) * p.k

            Item {
                id: face
                width: p.cardW * p.k; height: p.cardH * p.k
                PixelFrame { k: p.k; fill: "#0b0a0d"; edge: card.ws === p.activeWorkspace ? "#dcb57e" : "#3a3a44" }
                TapHandler {
                    // Only on the empty part: a window's own click goes to the window.
                    onTapped: (ev, b) => {
                        const c = face.childAt(point.position.x, point.position.y)
                        if (!c || !c.objectName.startsWith("window-")) p.workspaceChosen(card.ws)
                    }
                }

                Repeater {
                    model: card.mine
                    delegate: Item {
                        id: win
                        required property int modelData
                        required property int index
                        readonly property var w: p.windows[modelData]
                        readonly property bool sel: modelData === p.current
                        readonly property bool placed: w.x >= 0 && w.w > 0
                        // Unplaced windows share the card in a grid.
                        readonly property int n: card.mine.length
                        readonly property int gcols: Math.ceil(Math.sqrt(n))
                        readonly property int grows: Math.ceil(n / gcols)
                        readonly property real fx: placed ? w.x : (index % gcols) / gcols
                        readonly property real fy: placed ? w.y : Math.floor(index / gcols) / grows
                        readonly property real fw: placed ? w.w : 1 / gcols
                        readonly property real fh: placed ? w.h : 1 / grows
                        readonly property int inner: p.cardW - 4
                        readonly property int innerH: p.cardH - 4
                        objectName: "window-" + modelData
                        z: sel ? 2 : 1
                        x: (2 + Math.round(fx * inner)) * p.k
                        y: (2 + Math.round(fy * innerH)) * p.k
                        width: Math.max(6, Math.round(fw * inner) - 1) * p.k
                        height: Math.max(5, Math.round(fh * innerH) - 1) * p.k
                        clip: true

                        Rectangle { anchors.fill: parent; color: win.sel ? "#24262d" : "#1b1b21" }
                        Loader {
                            anchors.fill: parent
                            anchors.margins: p.k
                            active: p.thumb !== null
                            sourceComponent: p.thumb
                            onLoaded: { item.win = win.w; item.index = win.modelData }
                        }
                        Text {
                            visible: p.thumb === null || win.height > 30 * p.k
                            x: 2 * p.k; y: p.k
                            width: parent.width - 4 * p.k
                            elide: Text.ElideRight
                            text: win.w.cls || win.w.title
                            color: win.sel ? "#ebcfb1" : "#87776d"
                            font.family: p.fontFamily; font.pixelSize: Math.round(9 * p.fontScale)
                            renderType: Text.NativeRendering
                            style: Text.Outline; styleColor: "#0b0a0d"
                        }
                        // The frame: ember on the one Enter goes to.
                        Rectangle { anchors.fill: parent; color: "transparent"; border.width: p.k; border.color: win.sel ? "#c7582e" : "#5d534f" }
                        Rectangle { visible: win.w.focused; x: parent.width - 3 * p.k; y: p.k; width: 2 * p.k; height: 2 * p.k; color: "#dcb57e" }
                        HoverHandler { onHoveredChanged: if (hovered) p.selected = p.order.indexOf(win.modelData) }
                        TapHandler { onTapped: p.windowChosen(win.modelData) }
                        TapHandler { acceptedButtons: Qt.MiddleButton; onTapped: p.windowClosed(win.modelData) }
                    }
                }
            }
            Text {
                y: (p.cardH + 1) * p.k
                text: card.ws + (card.mine.length > 0 ? "  " + card.mine.length + (card.mine.length === 1 ? " window" : " windows") : "  empty")
                color: card.ws === p.activeWorkspace ? "#dcb57e" : "#5d534f"
                font.family: p.fontFamily; font.pixelSize: Math.round(9 * p.fontScale)
                renderType: Text.NativeRendering
            }
        }
    }

    Text {
        x: p.pad * p.k; y: (p.artH - p.pad - 10) * p.k
        width: (p.artW - 2 * p.pad) * p.k
        elide: Text.ElideRight
        text: p.current >= 0
            ? (p.windows[p.current].title || p.windows[p.current].cls) + "   enter goes there, delete closes it"
            : "no windows open; a number goes to that workspace"
        color: "#5d534f"
        font.family: p.fontFamily; font.pixelSize: Math.round(10 * p.fontScale)
        renderType: Text.NativeRendering
    }
}
