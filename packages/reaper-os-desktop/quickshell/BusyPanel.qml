// What's busy: every app you're running, with its share of the computer's
// time and the memory it holds, busiest first, and a way to end one that
// stopped answering or is eating the machine. Ctrl+Shift+Esc, as on Windows.
// Up and Down pick, Left and Right (or a click on the heading) sort by CPU or
// by memory, Enter or Delete asks to end the picked one and Enter again ends
// it, Esc steps back. The desktop's own parts are listed but never offered to
// end. Pure QtQuick, fed by Busy.qml, so it can be tested without Quickshell.
// Two screen pixels to the art pixel.
import QtQuick
import "busy.js" as B

Item {
    id: p
    property string fontFamily: "monospace"
    property real fontScale: 1
    property bool fontBold: true
    // [{ pid, name, title, cpu, mem, endable }], from busy.js rows()
    property var items: []
    property real cpuAll: -1                  // % of the whole computer, -1 not yet known
    property real mem: 0                      // kB in use
    property real memTotal: 0
    property string sortBy: "cpu"
    property real reveal: 1
    property bool animate: true
    property int selected: 0
    property int pickedPid: 0                 // the pick follows its app as the list re-sorts
    property bool asking: false               // "End X?" waiting for a second Enter

    signal ended(int pid)
    signal sorted(string by)
    signal closed()

    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    readonly property int artW: 260
    readonly property int pad: 5
    readonly property int rowH: 13
    readonly property int shownRows: 10
    readonly property int listY: pad + 24
    readonly property int artH: listY + shownRows * rowH + 4 + 22 + pad
    readonly property int cpuX: artW - 2 * pad - 66        // the CPU column's right edge, from the list's left
    width: artW * k
    height: artH * k

    readonly property var current: items.length ? items[Math.min(selected, items.length - 1)] : null
    onItemsChanged: {
        const i = items.findIndex(r => r.pid === pickedPid)
        if (i >= 0) selected = i
        else { selected = Math.min(selected, Math.max(0, items.length - 1)); asking = false }
        if (items.length) pickedPid = items[selected].pid
    }
    function move(d) {
        if (!items.length) return
        selected = Math.max(0, Math.min(items.length - 1, selected + d))
        pickedPid = items[selected].pid
        asking = false
    }
    function ask() { if (current && current.endable) asking = true }
    function end() {
        if (!current || !current.endable) return
        asking = false
        ended(current.pid)
    }
    function reset() { selected = 0; pickedPid = 0; asking = false; keys.forceActiveFocus() }

    transform: Translate { y: -Math.round((1 - p.reveal) * 6) * p.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: p.reveal; cell: p.k; axis: Qt.point(0.5, 0.2) }

    PixelFrame { k: p.k; fill: "#131217"; edge: "#5d534f" }
    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds }

    Item {
        id: keys
        objectName: "keys"
        focus: true
        Keys.onPressed: e => {
            if (e.key === Qt.Key_Down || (e.key === Qt.Key_Tab && !(e.modifiers & Qt.ShiftModifier))) p.move(1)
            else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) p.move(-1)
            else if (e.key === Qt.Key_PageDown) p.move(p.shownRows)
            else if (e.key === Qt.Key_PageUp) p.move(-p.shownRows)
            else if (e.key === Qt.Key_Left) { p.asking = false; p.sorted("cpu") }
            else if (e.key === Qt.Key_Right) { p.asking = false; p.sorted("mem") }
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Delete) { if (p.asking) p.end(); else p.ask() }
            else if (e.key === Qt.Key_Escape) { if (p.asking) p.asking = false; else p.closed() }
            else return
            e.accepted = true
        }
    }

    component Small: Text {
        color: "#87776d"
        font.family: p.fontFamily; font.pixelSize: Math.round(10 * p.fontScale)
        renderType: Text.NativeRendering
    }

    // -- the whole computer, and the headings --
    Small {
        x: p.pad * p.k; y: (p.pad + 1) * p.k
        text: "WHAT'S BUSY"
        font.letterSpacing: 1
    }
    Small {
        objectName: "whole"
        anchors.right: parent.right; anchors.rightMargin: p.pad * p.k
        y: (p.pad + 1) * p.k
        text: "cpu " + B.percent(p.cpuAll) + "   memory " + B.size(p.mem) + " of " + B.size(p.memTotal)
        color: "#bd8e59"
    }
    Rectangle { x: p.pad * p.k; y: (p.pad + 10) * p.k; width: (p.artW - 2 * p.pad) * p.k; height: p.k; color: "#2f3641" }
    Item {
        x: p.pad * p.k; y: (p.pad + 12) * p.k
        width: (p.artW - 2 * p.pad) * p.k; height: 10 * p.k
        Small { x: 5 * p.k; text: "app"; color: "#5d534f" }
        Small {
            objectName: "sort-cpu"
            anchors.right: parent.left; anchors.rightMargin: -p.cpuX * p.k
            text: "cpu"
            color: p.sortBy === "cpu" ? "#ebcfb1" : sc.hovered ? "#dcb57e" : "#5d534f"
            font.underline: p.sortBy === "cpu"
            HoverHandler { id: sc; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: { p.asking = false; p.sorted("cpu") } }
        }
        Small {
            objectName: "sort-mem"
            anchors.right: parent.right; anchors.rightMargin: 2 * p.k
            text: "memory"
            color: p.sortBy === "mem" ? "#ebcfb1" : sm.hovered ? "#dcb57e" : "#5d534f"
            font.underline: p.sortBy === "mem"
            HoverHandler { id: sm; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: { p.asking = false; p.sorted("mem") } }
        }
    }

    // -- the apps --
    ListView {
        id: list
        objectName: "list"
        x: p.pad * p.k; y: p.listY * p.k
        width: (p.artW - 2 * p.pad) * p.k; height: p.shownRows * p.rowH * p.k
        clip: true
        model: p.items
        currentIndex: p.selected
        highlightMoveDuration: p.animate ? 90 : 0
        boundsBehavior: Flickable.StopAtBounds
        Small {
            visible: p.items.length === 0
            y: 4 * p.k
            text: "looking..."
            color: "#5d534f"
        }
        delegate: Item {
            required property var modelData
            required property int index
            readonly property bool chosen: index === p.selected
            width: list.width; height: p.rowH * p.k
            Rectangle {
                anchors.fill: parent
                visible: parent.chosen
                color: "#1f1c22"
                Rectangle { width: p.k * 2; height: parent.height; color: p.asking ? "#e8803f" : "#c7582e" }
            }
            Text {
                x: 5 * p.k
                width: (p.cpuX - 36) * p.k
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                text: modelData.name
                color: !modelData.endable ? "#87776d" : parent.chosen ? "#f7e6cc" : "#ebcfb1"
                font.family: p.fontFamily; font.pixelSize: Math.round(12 * p.fontScale); font.bold: p.fontBold && parent.chosen
                renderType: Text.NativeRendering
            }
            // A gauge left of the CPU figure, how much at a glance: a dim
            // track, filled from the left.
            Rectangle {
                x: (p.cpuX - 52) * p.k; y: Math.round((p.rowH - 3) / 2) * p.k
                width: 30 * p.k; height: 3 * p.k
                color: "#24262d"
                Rectangle {
                    width: Math.min(30, Math.ceil(30 * Math.max(0, modelData.cpu) / 100)) * p.k; height: parent.height
                    color: modelData.cpu >= 50 ? "#c7582e" : "#87776d"
                }
            }
            Text {
                anchors.right: parent.left; anchors.rightMargin: -p.cpuX * p.k
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: B.percent(modelData.cpu)
                color: modelData.cpu >= 50 ? "#e8803f" : p.sortBy === "cpu" ? "#ebcfb1" : "#87776d"
                font.family: p.fontFamily; font.pixelSize: Math.round(11 * p.fontScale)
                renderType: Text.NativeRendering
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 2 * p.k
                height: parent.height
                verticalAlignment: Text.AlignVCenter
                text: B.size(modelData.mem)
                color: p.sortBy === "mem" ? "#ebcfb1" : "#87776d"
                font.family: p.fontFamily; font.pixelSize: Math.round(11 * p.fontScale)
                renderType: Text.NativeRendering
            }
            TapHandler {
                onTapped: {
                    if (p.selected === index && !p.asking) p.ask()
                    else { p.selected = index; p.pickedPid = modelData.pid; p.asking = false }
                    keys.forceActiveFocus()
                }
            }
        }
    }

    // -- the foot: what Enter does to the picked one, or the question --
    Rectangle { x: p.pad * p.k; y: (p.listY + p.shownRows * p.rowH + 2) * p.k; width: (p.artW - 2 * p.pad) * p.k; height: p.k; color: "#2f3641" }
    Text {
        objectName: "foot"
        x: p.pad * p.k; y: (p.listY + p.shownRows * p.rowH + 5) * p.k
        width: (p.artW - 2 * p.pad - (p.asking ? 92 : 0)) * p.k
        wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
        text: !p.current ? ""
            : p.asking ? "End " + p.current.name + "? Anything unsaved in it is lost."
            : !p.current.endable ? p.current.name + " is part of Reaper OS, so it isn't offered to end."
            : (p.current.title ? p.current.title + ". " : "") + "Enter ends it."
        color: p.asking ? "#ebcfb1" : "#5d534f"
        font.family: p.fontFamily; font.pixelSize: Math.round(10 * p.fontScale)
        renderType: Text.NativeRendering
    }
    Row {
        visible: p.asking
        anchors.right: parent.right; anchors.rightMargin: p.pad * p.k
        y: (p.listY + p.shownRows * p.rowH + 5) * p.k
        spacing: 8 * p.k
        Small {
            objectName: "end-it"
            text: "end it"
            color: ei.hovered ? "#f7e6cc" : "#e8803f"
            font.pixelSize: Math.round(11 * p.fontScale)
            HoverHandler { id: ei; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: p.end() }
        }
        Small {
            objectName: "keep-it"
            text: "keep it"
            color: ki.hovered ? "#dcb57e" : "#87776d"
            font.pixelSize: Math.round(11 * p.fontScale)
            HoverHandler { id: ki; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: { p.asking = false; keys.forceActiveFocus() } }
        }
    }
}
