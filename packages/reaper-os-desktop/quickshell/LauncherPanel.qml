// The app launcher's face: the reaper leans in, head tilted, while you type
// what you're looking for. A notched pixel frame two screen pixels to the art
// pixel, a search line with a block cursor, and up to eight matches; the one
// that Enter will open carries an ember. Start with > for actions (day,
// night, lock, power), or type a sum to have it worked out. Pure QtQuick:
// Launcher.qml feeds it the installed apps and actions, so it can be
// previewed without Quickshell.
import QtQuick

FocusScope {
    id: panel
    property var apps: []              // [{ name, generic, keywords, icon }]
    property var actions: []           // [{ id, name, hint, keywords }]
    property string portraitDir: "/usr/share/reaper-os/notify"
    property bool animate: true
    property int maxShown: 8
    property alias query: input.text
    property int selected: 0
    signal launch(int index)           // index into apps
    signal act(string id)              // an action's id
    signal copy(string text)           // a worked-out sum, for the clipboard
    signal closed()

    readonly property int k: 2
    readonly property int rowH: 13 * k

    // A sum, if the query is one: digits, + - * / % ^, brackets and dots only.
    function sum(q) {
        let e = q.trim()
        if (e.startsWith("=")) e = e.slice(1)
        if (!/^[\d\s.+\-*\/%^()]+$/.test(e) || !/\d/.test(e) || !/[+\-*\/%^]/.test(e.replace(/^\s*-/, ""))) return null
        try {
            const v = Function('"use strict"; return (' + e.replace(/\^/g, "**") + ")")()
            if (typeof v !== "number" || !isFinite(v)) return null
            return Number.isInteger(v) ? String(v) : String(Math.round(v * 1e10) / 1e10)
        } catch (_) { return null }
    }

    // What the list shows. A sum: its answer. ">": actions. Otherwise apps:
    // names that start with the query first, then names that contain it, then
    // the generic name and keywords. Empty query: every app, A to Z.
    readonly property var rows: {
        const raw = query
        const total = sum(raw)
        if (total !== null) return [{ kind: "sum", name: "= " + total, value: total }]
        if (raw.trim().startsWith(">")) {
            const q = raw.trim().slice(1).trim().toLowerCase()
            return actions.filter(a => q.length === 0 || a.name.toLowerCase().indexOf(q) >= 0
                                   || (a.keywords || []).some(w => String(w).indexOf(q) >= 0))
                          .slice(0, maxShown).map(a => ({ kind: "action", id: a.id, name: a.name, hint: a.hint || "" }))
        }
        const q = raw.trim().toLowerCase()
        const scored = []
        for (let i = 0; i < apps.length; i++) {
            const a = apps[i]
            const name = (a.name || "").toLowerCase()
            let score = -1
            if (q.length === 0) score = 0
            else if (name.startsWith(q)) score = 3
            else if (name.indexOf(q) >= 0) score = 2
            else if ((a.generic || "").toLowerCase().indexOf(q) >= 0
                     || (a.keywords || []).some(w => String(w).toLowerCase().indexOf(q) >= 0)) score = 1
            if (score >= 0) scored.push({ i: i, s: score, n: name })
        }
        scored.sort((x, y) => y.s - x.s || (x.n < y.n ? -1 : x.n > y.n ? 1 : 0))
        return scored.slice(0, maxShown).map(x => ({ kind: "app", index: x.i, name: apps[x.i].name, icon: apps[x.i].icon || "" }))
    }
    onQueryChanged: selected = 0

    function move(d) {
        if (rows.length === 0) return
        selected = (selected + d + rows.length) % rows.length
    }
    function choose(r) {
        if (!r) return
        if (r.kind === "app") launch(r.index)
        else if (r.kind === "action") act(r.id)
        else if (r.kind === "sum") copy(r.value)
    }
    function openSelected() {
        if (rows.length > 0) choose(rows[Math.min(selected, rows.length - 1)])
    }
    function reset() { input.text = ""; selected = 0; input.forceActiveFocus() }

    width: 200 * k
    height: 4 * k + 28 * k + 6 * k + Math.max(1, rows.length) * rowH + 14 * k

    // -- the frame, notched like the notifications --
    readonly property color ink: "#131217"
    readonly property color edge: "#5d534f"
    Rectangle { x: k; y: k; width: parent.width - 2 * k; height: parent.height - 2 * k; color: panel.ink }
    Rectangle { x: k; y: 0; width: parent.width - 2 * k; height: k; color: panel.edge }
    Rectangle { x: k; y: parent.height - k; width: parent.width - 2 * k; height: k; color: panel.edge }
    Rectangle { x: 0; y: k; width: k; height: parent.height - 2 * k; color: panel.edge }
    Rectangle { x: parent.width - k; y: k; width: k; height: parent.height - 2 * k; color: panel.edge }
    Rectangle { x: 2 * k; y: k; width: parent.width - 4 * k; height: k; color: "#24262d" }
    // Rust rim on the right edge, as on everything the moon doesn't light.
    Rectangle { x: parent.width - 2 * k; y: 3 * k; width: k; height: parent.height - 6 * k; color: "#5a2a20" }

    // -- the reaper, curious --
    Item {
        id: portrait
        x: 4 * k; y: 4 * k
        width: 32 * k; height: 28 * k
        clip: true
        property int frame: 0
        Image {
            source: "file://" + panel.portraitDir + "/portrait-curious.png"
            smooth: false
            width: sourceSize.width * panel.k
            height: sourceSize.height * panel.k
            x: -portrait.frame * 32 * panel.k
        }
        // He glances each time you type, then settles back.
        Timer { id: settle; interval: 420; onTriggered: portrait.frame = 0 }
        Connections {
            target: input
            function onTextChanged() { if (panel.animate) { portrait.frame = 1; settle.restart() } }
        }
        Rectangle { anchors.fill: parent; color: "transparent"; border.color: "#0b0a0d"; border.width: panel.k }
    }

    // -- the search line --
    Item {
        id: line
        x: portrait.x + portrait.width + 5 * k
        y: 4 * k
        width: panel.width - x - 5 * k
        height: 28 * k
        Text {
            y: 2 * panel.k
            text: "SEEK"
            color: "#87776d"
            font.family: "monospace"; font.pixelSize: 10; font.letterSpacing: 1
            renderType: Text.NativeRendering
        }
        Rectangle {   // the well the text sits in
            y: 10 * panel.k
            width: parent.width; height: 14 * panel.k
            color: "#0b0a0d"
            Rectangle { y: parent.height - panel.k; width: parent.width; height: panel.k; color: "#3a3236" }
        }
        TextInput {
            id: input
            x: 3 * panel.k
            y: 10 * panel.k + (14 * panel.k - height) / 2
            width: parent.width - 6 * panel.k
            focus: true
            color: "#ebcfb1"
            selectionColor: "#8f3c29"
            font.family: "monospace"; font.pixelSize: 14; font.bold: true
            renderType: Text.NativeRendering
            cursorDelegate: Rectangle {
                width: 2 * panel.k
                color: "#e8803f"
                property bool on: true
                visible: on
                Timer { running: panel.animate && panel.visible; repeat: true; interval: 530; onTriggered: parent.on = !parent.on }
            }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Down || (event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier))) { panel.move(1); event.accepted = true }
                else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) { panel.move(-1); event.accepted = true }
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { panel.openSelected(); event.accepted = true }
                else if (event.key === Qt.Key_Escape) { panel.closed(); event.accepted = true }
            }
        }
        Text {
            x: input.x; y: input.y
            visible: input.text.length === 0
            text: "what are you looking for"
            color: "#4d4347"
            font: input.font
            renderType: Text.NativeRendering
        }
    }

    // -- the matches --
    Column {
        id: list
        x: 4 * k
        y: 4 * k + 28 * k + 6 * k
        width: panel.width - 8 * k
        Repeater {
            model: panel.rows
            Item {
                id: row
                required property var modelData
                required property int index
                readonly property var app: modelData
                readonly property bool current: index === panel.selected
                width: list.width
                height: panel.rowH
                Rectangle {
                    anchors.fill: parent
                    color: row.current ? "#2a2428" : hover.hovered ? "#1d191d" : "transparent"
                }
                // The ember on the row Enter will open.
                Rectangle { x: 2 * panel.k; y: 5 * panel.k; width: 2 * panel.k; height: 3 * panel.k; color: "#e8803f"; visible: row.current }
                Rectangle { x: 2 * panel.k; y: 4 * panel.k; width: panel.k; height: panel.k; color: "#f6b46a"; visible: row.current }
                Image {
                    x: 7 * panel.k
                    y: (parent.height - height) / 2
                    width: 10 * panel.k; height: 10 * panel.k
                    sourceSize: Qt.size(width, height)
                    source: row.app.kind === "app" && row.app.icon ? row.app.icon : ""
                    visible: status === Image.Ready
                    asynchronous: true
                }
                Text {
                    x: 20 * panel.k
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - 3 * panel.k
                    text: row.app.name + (row.app.hint ? "  <font color=\"#5d534f\">" + row.app.hint + "</font>" : "")
                    textFormat: row.app.hint ? Text.StyledText : Text.PlainText
                    color: row.app.kind === "sum" ? "#dcb57e" : row.current ? "#f7e6cc" : "#ab9a8c"
                    font.family: "monospace"; font.pixelSize: 13; font.bold: row.current
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }
                HoverHandler { id: hover; onHoveredChanged: if (hovered) panel.selected = row.index }
                TapHandler { onTapped: panel.choose(row.modelData) }
                // Actions and sums get a small glyph where an app has its icon.
                Text {
                    x: 9 * panel.k
                    anchors.verticalCenter: parent.verticalCenter
                    visible: row.app.kind !== "app"
                    text: row.app.kind === "sum" ? "=" : ">"
                    color: "#c7582e"
                    font.family: "monospace"; font.pixelSize: 13; font.bold: true
                    renderType: Text.NativeRendering
                }
            }
        }
        Text {
            visible: panel.rows.length === 0
            height: panel.rowH
            x: 20 * panel.k
            verticalAlignment: Text.AlignVCenter
            text: "nothing by that name"
            color: "#5d534f"
            font.family: "monospace"; font.pixelSize: 12
            renderType: Text.NativeRendering
        }
    }

    // A quiet reminder of what else it does.
    Text {
        x: 6 * k
        y: panel.height - 11 * k
        text: ">  actions      2+2  sums"
        color: "#4d4347"
        font.family: "monospace"; font.pixelSize: 10; font.letterSpacing: 1
        renderType: Text.NativeRendering
    }
}
