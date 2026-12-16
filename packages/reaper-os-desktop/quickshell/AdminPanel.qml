// The admin password prompt's panel: what an app wants to do as the admin,
// whose password it takes, and a box for it. Enter allows, Esc or Refuse
// refuses. A wrong password says so and lets you try again. Pure QtQuick,
// fed by AdminPrompt.qml (Polkit), so it can be tested without Quickshell.
// The password goes straight to Polkit and is cleared from the box at once.
import QtQuick

Item {
    id: p
    property string fontFamily: "monospace"
    property real fontScale: 1
    property string titleFamily: fontFamily
    property real titleScale: fontScale
    property bool fontBold: true
    property string message: ""            // the app's own words for the action
    property string who: ""                // whose password: the admin it asks as
    property string prompt: ""             // PAM's prompt, "Password: " most often
    property bool echo: false              // PAM wants it shown (a username, a code)
    property string note: ""               // PAM's extra message, if any
    property bool noteIsError: false
    property bool failed: false            // the last try was wrong
    property bool waiting: false           // Polkit is checking, no box to type in
    property real reveal: 1
    property bool animate: true

    signal submitted(string text)
    signal cancelled()

    component Btn: Item {
        id: btn
        property string text: ""
        property bool main: false
        signal pressed()
        width: label.implicitWidth + 8 * p.k; height: 11 * p.k
        PixelFrame { k: p.k; steps: [1]; fill: btn.main ? "#2a1712" : "#131217"; edge: hover.hovered ? "#e8803f" : btn.main ? "#8f3c29" : "#3b3533"; lip: "transparent" }
        Text {
            id: label
            anchors.centerIn: parent
            text: btn.text
            color: btn.main ? "#f7e6cc" : "#ab9a8c"
            font.family: p.fontFamily; font.pixelSize: Math.round(11 * p.fontScale)
            renderType: Text.NativeRendering
        }
        HoverHandler { id: hover }
        TapHandler { onTapped: btn.pressed() }
    }

    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    readonly property int artW: 240
    readonly property int pad: 6
    readonly property string promptText: {
        const t = prompt.replace(/[:\s]+$/, "").trim()
        return !t || /^password$/i.test(t) ? "password" : t.toLowerCase()
    }
    width: artW * p.k
    height: body.height + 2 * pad * p.k

    function submit() {
        if (waiting) return
        const t = input.text
        input.text = ""
        submitted(t)
    }
    function reset() { input.text = ""; input.forceActiveFocus() }

    transform: Translate { y: -Math.round((1 - p.reveal) * 6) * p.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: p.reveal; cell: p.k; axis: Qt.point(0.5, 0.3) }

    PixelFrame { k: p.k; fill: "#131217"; edge: "#5d534f" }
    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds }

    Column {
        id: body
        x: p.pad * p.k; y: p.pad * p.k
        width: (p.artW - 2 * p.pad) * p.k
        spacing: 3 * p.k

        Text {
            text: "AN APP ASKS TO ACT AS THE ADMIN"
            color: "#87776d"
            font.family: p.fontFamily; font.pixelSize: Math.round(10 * p.fontScale); font.letterSpacing: 1
            renderType: Text.NativeRendering
        }
        Text {
            objectName: "admin-message"
            width: parent.width
            text: p.message || "An app wants to change something only the admin can."
            wrapMode: Text.Wrap
            color: "#ebcfb1"
            font.family: p.fontFamily; font.pixelSize: Math.round(14 * p.fontScale); font.bold: p.fontBold
            renderType: Text.NativeRendering
        }
        Text {
            objectName: "admin-who"
            visible: p.who.length > 0
            width: parent.width
            text: "Allow it with " + p.who + "'s password."
            wrapMode: Text.Wrap
            color: "#ab9a8c"
            font.family: p.fontFamily; font.pixelSize: Math.round(12 * p.fontScale)
            renderType: Text.NativeRendering
        }
        Text {
            objectName: "admin-note"
            visible: text.length > 0
            width: parent.width
            text: p.failed ? "That wasn't it. Try again." : p.note
            wrapMode: Text.Wrap
            color: p.failed || p.noteIsError ? "#d0674a" : "#ab9a8c"
            font.family: p.fontFamily; font.pixelSize: Math.round(12 * p.fontScale)
            renderType: Text.NativeRendering
        }
        Rectangle {
            width: parent.width; height: 14 * p.k
            color: "#0b0a0d"
            Rectangle { y: parent.height - p.k; width: parent.width; height: p.k; color: p.failed ? "#8f3c29" : "#3b3533" }
            TextInput {
                id: input
                objectName: "admin-input"
                x: 3 * p.k
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 6 * p.k
                focus: true
                readOnly: p.waiting
                echoMode: p.echo ? TextInput.Normal : TextInput.Password
                passwordCharacter: "*"
                color: "#ebcfb1"
                selectionColor: "#8f3c29"
                font.family: p.fontFamily; font.pixelSize: Math.round(14 * p.fontScale); font.bold: p.fontBold
                renderType: Text.NativeRendering
                cursorDelegate: Rectangle {
                    width: 2 * p.k
                    color: "#e8803f"
                    property bool on: true
                    visible: on && !p.waiting
                    Timer { running: p.animate && p.visible; repeat: true; interval: 530; onTriggered: parent.on = !parent.on }
                }
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { p.submit(); e.accepted = true }
                    else if (e.key === Qt.Key_Escape) { input.text = ""; p.cancelled(); e.accepted = true }
                }
            }
            Text {
                x: input.x; anchors.verticalCenter: parent.verticalCenter
                visible: input.text.length === 0
                text: p.waiting ? "checking..." : p.promptText
                color: "#514741"
                font: input.font
                renderType: Text.NativeRendering
            }
        }
        Item {
            width: parent.width; height: 12 * p.k
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Enter allows · Esc refuses"
                color: "#514741"
                font.family: p.fontFamily; font.pixelSize: Math.round(11 * p.fontScale)
                renderType: Text.NativeRendering
            }
            Row {
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                spacing: 4 * p.k
                Btn { objectName: "admin-refuse"; text: "Refuse"; onPressed: { input.text = ""; p.cancelled() } }
                Btn { objectName: "admin-allow"; text: "Allow"; main: true; onPressed: p.submit() }
            }
        }
    }
}
