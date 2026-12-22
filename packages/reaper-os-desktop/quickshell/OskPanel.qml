// Keys on the screen: a keyboard along the bottom for a 2-in-1 folded into a
// tablet, or a touchscreen with no keyboard to hand. Each key says what to
// type as wtype's arguments (send), and Osk.qml hands them to wtype, which
// types into whatever window has the focus; the keyboard never takes it.
// Shift once for one capital, twice for caps lock; Ctrl holds for the next
// key (Ctrl, then C, copies). "?123" and "abc" swap the letters for digits
// and symbols; del repeats while held; "hide" puts it away. Pure QtQuick, so
// it can be tested without Quickshell. Two screen pixels to the art pixel.
import QtQuick

Item {
    id: o
    property string fontFamily: "monospace"
    property real fontScale: 1
    property bool fontBold: true
    property real reveal: 1
    property bool animate: true
    property string page: "abc"               // "abc" or "123"
    property int shift: 0                     // 0 off, 1 the next letter, 2 caps lock
    property bool ctrl: false                 // held for the next key

    signal send(var args)                     // wtype's arguments for one key
    signal hide()

    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    readonly property int pad: 3
    readonly property int gap: 2
    readonly property int keyH: 20
    readonly property int artW: Math.max(220, Math.min(560, Math.floor(width / k)))
    // Every row is eleven units wide; a unit carries its share of the gaps,
    // so a row of six keys ends where a row of eleven does.
    readonly property real pitch: (artW - 2 * pad + gap) / 11
    readonly property int artH: 2 * pad + 4 * keyH + 3 * gap
    implicitHeight: artH * k

    // A row is keys of [label, what it does, width in units]; what it does
    // is a character to type, or a name: del, enter, shift, ctrl, page, hide,
    // tab, esc, space, left, right, up, down.
    readonly property var pages: ({
        abc: [
            [["q", "q"], ["w", "w"], ["e", "e"], ["r", "r"], ["t", "t"], ["y", "y"], ["u", "u"], ["i", "i"], ["o", "o"], ["p", "p"], ["del", "del"]],
            [["a", "a"], ["s", "s"], ["d", "d"], ["f", "f"], ["g", "g"], ["h", "h"], ["j", "j"], ["k", "k"], ["l", "l"], ["enter", "enter", 2]],
            [["shift", "shift"], ["z", "z"], ["x", "x"], ["c", "c"], ["v", "v"], ["b", "b"], ["n", "n"], ["m", "m"], [",", ","], [".", "."], ["shift", "shift"]],
            [["?123", "page", 1.5], ["ctrl", "ctrl"], ["", "space", 5], ["<", "left"], [">", "right"], ["hide", "hide", 1.5]]
        ],
        "123": [
            [["1", "1"], ["2", "2"], ["3", "3"], ["4", "4"], ["5", "5"], ["6", "6"], ["7", "7"], ["8", "8"], ["9", "9"], ["0", "0"], ["del", "del"]],
            [["@", "@"], ["#", "#"], ["$", "$"], ["%", "%"], ["&", "&"], ["-", "-"], ["+", "+"], ["(", "("], [")", ")"], ["enter", "enter", 2]],
            [["tab", "tab"], ["*", "*"], ["\"", "\""], ["'", "'"], [":", ":"], [";", ";"], ["!", "!"], ["?", "?"], ["/", "/"], ["_", "_"], ["esc", "esc"]],
            [["abc", "page", 1.5], ["ctrl", "ctrl"], ["", "space", 5], ["^", "up"], ["v", "down"], ["hide", "hide", 1.5]]
        ]
    })
    readonly property var names: ({ del: "BackSpace", enter: "Return", tab: "Tab", esc: "Escape", space: "space",
                                    left: "Left", right: "Right", up: "Up", down: "Down" })

    function press(what) {
        if (what === "shift") { shift = shift === 0 ? 1 : shift === 1 ? 2 : 0; return }
        if (what === "ctrl") { ctrl = !ctrl; return }
        if (what === "page") { page = page === "abc" ? "123" : "abc"; return }
        if (what === "hide") { shift = 0; ctrl = false; hide(); return }
        let args
        if (names[what] !== undefined) args = ["-k", names[what]]
        else {
            const ch = shift > 0 && page === "abc" ? what.toUpperCase() : what
            // With Ctrl a key goes as itself, not as typed text.
            args = ctrl ? ["-k", ch] : ["--", ch]
            if (shift === 1 && page === "abc" && /[a-z]/.test(what)) shift = 0
        }
        if (ctrl) { args = ["-M", "ctrl"].concat(args, ["-m", "ctrl"]); ctrl = false }
        send(args)
    }

    transform: Translate { y: Math.round((1 - o.reveal) * 8) * o.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: o.reveal; cell: o.k; axis: Qt.point(0.5, 1) }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: o.artW * o.k; height: o.artH * o.k
        color: "#0b0a0d"
        Rectangle { width: parent.width; height: o.k; color: "#5d534f" }

        Column {
            x: o.pad * o.k; y: o.pad * o.k
            spacing: o.gap * o.k
            Repeater {
                model: o.pages[o.page]
                Item {
                    id: row
                    required property var modelData
                    width: (o.artW - 2 * o.pad) * o.k; height: o.keyH * o.k
                    // Where each key starts, in units from the left.
                    readonly property var starts: { let a = [], at = 0; for (const kk of modelData) { a.push(at); at += kk[2] || 1 } return a }
                    Repeater {
                        model: row.modelData
                        Item {
                            id: key
                            required property var modelData
                            required property int index
                            readonly property string what: modelData[1]
                            readonly property real units: modelData[2] || 1
                            readonly property int at: Math.round(row.starts[index] * o.pitch)
                            x: at * o.k
                            readonly property bool lit: (what === "shift" && o.shift > 0) || (what === "ctrl" && o.ctrl) || tap.pressed
                            objectName: "key-" + what
                            width: (Math.round((row.starts[index] + units) * o.pitch) - o.gap - at) * o.k
                            height: o.keyH * o.k
                            PixelFrame {
                                k: o.k; steps: [1]
                                fill: key.lit ? "#5a2a1d" : (key.what.length > 1 && key.what !== "space" ? "#1b1b21" : "#24262d")
                                edge: key.lit ? "#c7582e" : "#3b3533"
                                lip: "transparent"
                            }
                            Text {
                                anchors.centerIn: parent
                                text: key.what === "shift" && o.shift === 2 ? "CAPS"
                                    : key.what.length === 1 && o.shift > 0 && o.page === "abc" ? key.modelData[0].toUpperCase()
                                    : key.modelData[0]
                                color: key.lit ? "#f7e6cc" : key.what.length > 1 ? "#87776d" : "#ebcfb1"
                                font.family: o.fontFamily
                                font.pixelSize: Math.round((key.what.length > 1 ? 10 : 14) * o.fontScale)
                                font.bold: o.fontBold && key.what.length === 1
                                renderType: Text.NativeRendering
                            }
                            // del repeats while it's held, like a real key.
                            Timer {
                                property bool held: false
                                interval: held ? 70 : 400
                                repeat: true
                                running: tap.pressed && key.what === "del"
                                onRunningChanged: if (!running) held = false
                                onTriggered: { held = true; o.press("del") }
                            }
                            TapHandler {
                                id: tap
                                onTapped: o.press(key.what)
                            }
                        }
                    }
                }
            }
        }
    }
}
