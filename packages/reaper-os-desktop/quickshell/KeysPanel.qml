// Every shortcut on one sheet, on Super+/ (or "> keys" in the launcher):
// four groups in two columns, keys on little stone caps. Esc, Super+/ again
// or a click outside closes it. check.sh holds this list against hyprland.lua.
// Pure QtQuick: KeySheet.qml wires it up, so it can be previewed alone.
import QtQuick

FocusScope {
    id: s
    property real reveal: 1
    signal closed()

    readonly property int k: 2
    readonly property int pad: 8
    readonly property int colW: 162
    readonly property int rowH: 12
    readonly property var groups: [
        { name: "the desktop", keys: [
            ["Super Space", "launcher; > for actions"],
            ["Super Enter", "terminal"],
            ["Super A", "quick settings"],
            ["Super ,", "settings"],
            ["Super L", "lock"],
            ["Super Esc", "power menu"],
            ["Super /", "this sheet"] ] },
        { name: "windows", keys: [
            ["Super Q", "close"],
            ["Super F", "fullscreen"],
            ["Super V", "float or tile"],
            ["Super arrows", "move focus"],
            ["Super drag", "move a window"],
            ["Super right-drag", "resize it"] ] },
        { name: "workspaces", keys: [
            ["Super 1-5", "go to one"],
            ["Super Shift 1-5", "send the window there"] ] },
        { name: "and the rest", keys: [
            ["Super Shift D", "show or hide him"],
            ["Print", "screenshot a region"],
            ["Super Alt S", "screen reader on or off"],
            ["Super Shift E", "leave Hyprland"] ] }
    ]
    readonly property int leftRows: groups[0].keys.length + groups[1].keys.length + 2
    readonly property int rightRows: groups[2].keys.length + groups[3].keys.length + 2
    readonly property int artH: pad * 2 + 14 + Math.max(leftRows, rightRows) * rowH + 6
    width: (pad * 3 + colW * 2) * k
    height: artH * k

    focus: true
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Slash || event.key === Qt.Key_Question) { closed(); event.accepted = true }
    }

    transform: Translate { y: -Math.round((1 - s.reveal) * 6) * s.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: s.reveal; cell: s.k; axis: Qt.point(0.5, 0.3) }

    Rectangle { x: s.k; y: s.k; width: parent.width - 2 * s.k; height: parent.height - 2 * s.k; color: "#131217" }
    Rectangle { x: s.k; y: 0; width: parent.width - 2 * s.k; height: s.k; color: "#5d534f" }
    Rectangle { x: s.k; y: parent.height - s.k; width: parent.width - 2 * s.k; height: s.k; color: "#5d534f" }
    Rectangle { x: 0; y: s.k; width: s.k; height: parent.height - 2 * s.k; color: "#5d534f" }
    Rectangle { x: parent.width - s.k; y: s.k; width: s.k; height: parent.height - 2 * s.k; color: "#5d534f" }
    Rectangle { x: 2 * s.k; y: s.k; width: parent.width - 4 * s.k; height: s.k; color: "#24262d" }
    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds }

    Text {
        x: s.pad * s.k; y: s.pad * s.k
        text: "keys"
        color: "#87776d"
        font.family: "monospace"; font.pixelSize: 12; font.bold: true; font.letterSpacing: 2
        renderType: Text.NativeRendering
    }
    Text {
        anchors.right: parent.right; anchors.rightMargin: s.pad * s.k
        y: s.pad * s.k
        text: "esc to close"
        color: "#6b5f59"
        font.family: "monospace"; font.pixelSize: 11
        renderType: Text.NativeRendering
    }

    component Group: Column {
        id: g
        property var group
        spacing: 0
        Text {
            height: s.rowH * s.k
            verticalAlignment: Text.AlignVCenter
            text: g.group.name
            color: "#c7582e"
            font.family: "monospace"; font.pixelSize: 12; font.bold: true
            renderType: Text.NativeRendering
        }
        Repeater {
            model: g.group.keys
            Item {
                required property var modelData
                width: s.colW * s.k; height: s.rowH * s.k
                Rectangle {
                    y: s.k
                    width: cap.implicitWidth + 8 * s.k; height: (s.rowH - 2) * s.k
                    color: "#1f1d22"; border.width: s.k; border.color: "#3a3236"
                    Text {
                        id: cap
                        anchors.centerIn: parent
                        text: modelData[0]
                        color: "#bd8e59"
                        font.family: "monospace"; font.pixelSize: 12; font.bold: true
                        renderType: Text.NativeRendering
                    }
                }
                Text {
                    x: 76 * s.k; height: s.rowH * s.k
                    verticalAlignment: Text.AlignVCenter
                    width: (s.colW - 76) * s.k
                    elide: Text.ElideRight
                    text: modelData[1]
                    color: "#ebcfb1"
                    font.family: "monospace"; font.pixelSize: 12
                    renderType: Text.NativeRendering
                }
            }
        }
    }

    Column {
        x: s.pad * s.k; y: (s.pad + 14) * s.k
        spacing: 2 * s.k
        Group { group: s.groups[0] }
        Group { group: s.groups[1] }
    }
    Column {
        x: (s.pad * 2 + s.colW) * s.k; y: (s.pad + 14) * s.k
        spacing: 2 * s.k
        Group { group: s.groups[2] }
        Group { group: s.groups[3] }
    }
}
