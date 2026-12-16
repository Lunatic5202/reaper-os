// Quick notes (Super+N): one page of plain text that's always there. Type,
// and it's kept; Esc or Super+N closes it. A line that starts "- [ ]" is a
// task: Ctrl+Enter ticks or unticks the line you're on, and "- " lines keep
// their dash when you press Enter. Ctrl+D stamps the date. The words are
// Notes.qml's to keep; this is pure QtQuick, so it can be tested alone.
// Two screen pixels to the art pixel.
import QtQuick

FocusScope {
    id: p
    // Fonts and text size from Look.qml, through the window that holds
    // this; plain monospace when it is shown on its own.
    property string fontFamily: "monospace"
    property real fontScale: 1
    property string titleFamily: fontFamily
    property real titleScale: fontScale
    property bool fontBold: true
    property real reveal: 1
    property bool animate: true
    property string timeFormat: "hh:mm"     // the stamp's time, as the clock shows it
    property string where: ""          // shown under the page: where it's kept
    property alias text: page.text
    readonly property bool empty: page.length === 0

    signal edited(string text)        // every change; Notes.qml waits a moment, then keeps it
    signal closed(string text)

    // Screen pixels per art pixel: 2, or with fractional scaling the nearest
    // whole number of real pixels (3 at 125%), so every pixel stays even.
    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    readonly property int pad: 6
    readonly property int artW: 280
    readonly property int artH: 190
    width: artW * k
    height: artH * k
    focus: true

    // Put the caret at the end, ready to add a line.
    function ready() { page.forceActiveFocus(); page.cursorPosition = page.length }

    // The line the caret is on, as [start, end) in the text.
    function lineAt(pos) {
        const t = page.text
        const a = t.lastIndexOf("\n", pos - 1) + 1
        let b = t.indexOf("\n", pos)
        if (b < 0) b = t.length
        return [a, b]
    }
    function tick() {
        const pos = page.cursorPosition
        const [a, b] = lineAt(pos)
        const line = page.text.slice(a, b)
        const m = /^(\s*)- \[( |x|X)\] ?/.exec(line)
        let next
        if (m) next = m[1] + "- [" + (m[2] === " " ? "x" : " ") + "] " + line.slice(m[0].length)
        else {
            const d = /^(\s*)(- )?/.exec(line)
            next = d[1] + "- [ ] " + line.slice(d[0].length)
        }
        page.remove(a, b)
        page.insert(a, next)
        page.cursorPosition = Math.min(a + next.length, Math.max(a, pos + next.length - line.length))
    }
    // Enter on a list line carries its dash (and an empty box) on; Enter on
    // an empty one ends the list.
    function newline() {
        const pos = page.cursorPosition
        const [a] = lineAt(pos)
        const head = page.text.slice(a, pos)
        const m = /^(\s*)- (\[[ xX]\] )?/.exec(head)
        if (!m) return false
        if (head.length === m[0].length) {        // nothing after the dash: stop the list
            page.remove(a, pos)
            page.insert(a, "\n")
            return true
        }
        const carry = m[1] + "- " + (m[2] ? "[ ] " : "")
        page.insert(pos, "\n" + carry)
        page.cursorPosition = pos + 1 + carry.length
        return true
    }
    function stamp() {
        const d = new Date()
        const s = d.toLocaleDateString(Qt.locale(), "ddd d MMM yyyy") + ", " + Qt.formatTime(d, p.timeFormat)
        page.insert(page.cursorPosition, s)
    }

    transform: Translate { y: -Math.round((1 - p.reveal) * 6) * p.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: p.reveal; cell: p.k; axis: Qt.point(0.5, 0.2) }

    PixelFrame { k: p.k; fill: "#131217"; edge: "#5d534f" }
    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds }

    Text {
        x: p.pad * p.k; y: (p.pad + 1) * p.k
        text: "NOTES"
        color: "#87776d"
        font.family: p.fontFamily; font.pixelSize: Math.round(10 * p.fontScale); font.letterSpacing: 1
        renderType: Text.NativeRendering
    }
    Text {
        objectName: "notes-count"
        anchors.right: parent.right; anchors.rightMargin: p.pad * p.k
        y: (p.pad + 1) * p.k
        readonly property int open: (page.text.match(/^\s*- \[ \]/gm) || []).length
        readonly property int done: (page.text.match(/^\s*- \[[xX]\]/gm) || []).length
        text: open + done === 0 ? "" : done + " of " + (open + done) + " done"
        color: open === 0 && done > 0 ? "#dcb57e" : "#5d534f"
        font.family: p.fontFamily; font.pixelSize: Math.round(10 * p.fontScale)
        renderType: Text.NativeRendering
    }

    // The page: ink, with a faint ruled line every row like a ledger.
    Rectangle {
        id: sheet
        x: p.pad * p.k; y: (p.pad + 11) * p.k
        width: (p.artW - 2 * p.pad) * p.k
        height: (p.artH - 2 * p.pad - 11 - 12) * p.k
        color: "#0b0a0d"
        clip: true
        Rectangle { y: parent.height - p.k; width: parent.width; height: p.k; color: "#3b3533"; z: 2 }
        Flickable {
            id: flick
            anchors.fill: parent
            anchors.margins: 3 * p.k
            contentWidth: width
            contentHeight: page.contentHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            function keepInView(r) {
                if (r.y < contentY) contentY = r.y
                else if (r.y + r.height > contentY + height) contentY = r.y + r.height - height
            }
            FontMetrics { id: fm; font: page.font }
            Repeater {
                model: Math.ceil(Math.max(flick.height, page.contentHeight) / Math.max(1, fm.lineSpacing)) + 1
                Rectangle {
                    y: Math.round(((index + 1) * fm.lineSpacing) / p.k) * p.k - p.k
                    width: flick.width; height: p.k
                    color: "#18161b"
                }
            }
            TextEdit {
                id: page
                objectName: "notes-page"
                width: flick.width
                focus: true
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                color: "#ebcfb1"
                selectionColor: "#8f3c29"
                selectedTextColor: "#f7e6cc"
                font.family: p.fontFamily; font.pixelSize: Math.round(13 * p.fontScale)
                renderType: Text.NativeRendering
                onCursorRectangleChanged: flick.keepInView(cursorRectangle)
                onTextChanged: p.edited(text)
                cursorDelegate: Rectangle {
                    width: 2 * p.k
                    color: "#e8803f"
                    property bool on: true
                    visible: on
                    Timer { running: p.animate && p.visible; repeat: true; interval: 530; onTriggered: parent.on = !parent.on }
                }
                Keys.onPressed: e => {
                    const ctrl = e.modifiers & Qt.ControlModifier
                    if (e.key === Qt.Key_Escape) { p.closed(page.text); e.accepted = true }
                    else if (ctrl && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) { p.tick(); e.accepted = true }
                    else if (ctrl && e.key === Qt.Key_D) { p.stamp(); e.accepted = true }
                    else if (!ctrl && !(e.modifiers & Qt.ShiftModifier) && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) e.accepted = p.newline()
                }
            }
        }
        Text {
            visible: p.empty
            x: 3 * p.k; y: 3 * p.k
            width: parent.width - 6 * p.k
            wrapMode: Text.Wrap
            text: "write anything; it's kept as you type.\n- [ ] a line like this is a task: ctrl enter ticks it"
            color: "#514741"
            font.family: p.fontFamily; font.pixelSize: Math.round(13 * p.fontScale)
            renderType: Text.NativeRendering
        }
    }
    Text {
        x: p.pad * p.k
        y: (p.artH - p.pad - 9) * p.k
        width: (p.artW - 2 * p.pad) * p.k
        elide: Text.ElideMiddle
        text: "esc closes  ctrl enter ticks  ctrl d dates" + (p.where ? "    " + p.where : "")
        color: "#5d534f"
        font.family: p.fontFamily; font.pixelSize: Math.round(10 * p.fontScale)
        renderType: Text.NativeRendering
    }
}
