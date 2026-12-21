// Every shortcut on one sheet, on Super+/ (or "> keys" in the launcher):
// five groups in three columns, keys on little stone caps. Esc, Super+/ again
// or a click outside closes it. check.sh holds this list against hyprland.lua.
// Pure QtQuick: KeySheet.qml wires it up, so it can be previewed alone.
import QtQuick

FocusScope {
    id: s
    // Fonts and text size from Look.qml, through the window that holds
    // this; plain monospace when it is shown on its own.
    property string fontFamily: "monospace"
    property real fontScale: 1
    property string titleFamily: fontFamily
    property real titleScale: fontScale
    // Pixel fonts have no bold, and a made-up one smears them.
    property bool fontBold: true
    property real reveal: 1
    signal closed()

    // Screen pixels per art pixel: 2, or with fractional scaling the nearest
    // whole number of real pixels (3 at 125%), so every pixel stays even.
    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    readonly property int pad: 8
    readonly property int colW: 182
    readonly property int rowH: 12
    readonly property var groups: [
        { name: "the desktop", keys: [
            ["Super Space", "launcher; > for actions"],
            ["Super Enter", "terminal"],
            ["Super A", "quick settings"],
            ["Super D", "dashboard"],
            ["Super V", "clipboard history"],
            ["Super .", "emoji"],
            ["Super N", "quick notes"],
            ["Super ,", "settings"],
            ["Super L", "lock"],
            ["Super Esc", "power menu"],
            ["Ctrl Shift Esc", "what's busy"],
            ["Super /", "this sheet"] ] },
        { name: "workspaces", keys: [
            ["Super 1-5", "go to one"],
            ["Super Shift 1-5", "send the window there"],
            ["Super wheel", "step through them"],
            ["Super `", "open the pocket"],
            ["Super Shift `", "pocket the window"] ] },
        { name: "windows", keys: [
            ["Super Tab", "every open window"],
            ["Alt Tab", "the next window"], ["Alt Shift Tab", "the one before"],
            ["Super Q", "close"], ["Super Shift Q", "force close"],
            ["Super F", "fullscreen"],
            ["Super Shift F", "fill the screen, keep the bar"],
            ["Super T", "float or tile"],
            ["Super K", "keep on top"],
            ["Super arrows", "move focus"],
            ["Super Shift arrows", "move the window"],
            ["Super Ctrl arrows", "resize the window"],
            ["Super drag", "move a window"],
            ["Super right-drag", "resize it"] ] },
        { name: "the touchpad", keys: [
            ["3 fingers side", "the next workspace"],
            ["3 fingers up", "every open window"],
            ["3 fingers down", "launcher"],
            ["3 fingers pinch", "zoom in or out"],
            ["4 fingers side", "the next window"],
            ["4 fingers up", "fill the screen"],
            ["4 fingers down", "close the window"] ] },
        { name: "and the rest", keys: [
            ["Super Shift D", "show or hide him"],
            ["Print", "screenshot a region"],
            ["Shift Print", "screenshot the screen"],
            ["Super Shift S", "capture panel"],
            ["Super Shift R", "record or stop"],
            ["Super Shift M", "mark up a screenshot"], ["Super Shift C", "pick a colour off the screen"], ["Super Shift T", "copy text from the screen"], ["Super Shift B", "read a QR code or barcode"],
            ["Super P", "switch the second screen"],
            ["Super M", "mute the microphone"],
            ["Super Alt S", "screen reader on or off"],
            ["Super =", "zoom in"], ["Super -", "zoom out"], ["Super 0", "normal size"],
            ["Super Shift E", "leave Hyprland"] ] }
    ]
    readonly property int leftRows: groups[0].keys.length + groups[1].keys.length + 2
    readonly property int midRows: groups[2].keys.length + groups[3].keys.length + 2
    readonly property int rightRows: groups[4].keys.length + 1
    readonly property int artH: pad * 2 + 14 + Math.max(leftRows, midRows, rightRows) * rowH + 6
    width: (pad * 4 + colW * 3) * k
    height: artH * k

    focus: true
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape || event.key === Qt.Key_Slash || event.key === Qt.Key_Question) { closed(); event.accepted = true }
    }

    transform: Translate { y: -Math.round((1 - s.reveal) * 6) * s.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: s.reveal; cell: s.k; axis: Qt.point(0.5, 0.3) }

    PixelFrame { k: s.k; fill: "#131217"; edge: "#5d534f" }
    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds }

    Text {
        x: s.pad * s.k; y: s.pad * s.k
        text: "keys"
        color: "#87776d"
        font.family: s.fontFamily; font.pixelSize: Math.round(12 * s.fontScale); font.bold: s.fontBold; font.letterSpacing: 2
        renderType: Text.NativeRendering
    }
    Text {
        anchors.right: parent.right; anchors.rightMargin: s.pad * s.k
        y: s.pad * s.k
        text: "esc to close"
        color: "#6b5f59"
        font.family: s.fontFamily; font.pixelSize: Math.round(11 * s.fontScale)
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
            font.family: s.fontFamily; font.pixelSize: Math.round(12 * s.fontScale); font.bold: s.fontBold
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
                    color: "transparent"
                    PixelFrame { k: s.k; steps: [1]; fill: "#1f1d22"; edge: "#3b3533"; lip: "transparent" }
                    Text {
                        id: cap
                        anchors.centerIn: parent
                        text: modelData[0]
                        color: "#bd8e59"
                        font.family: s.fontFamily; font.pixelSize: Math.round(12 * s.fontScale); font.bold: s.fontBold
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
                    font.family: s.fontFamily; font.pixelSize: Math.round(12 * s.fontScale)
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
    Column {
        x: (s.pad * 3 + s.colW * 2) * s.k; y: (s.pad + 14) * s.k
        spacing: 2 * s.k
        Group { group: s.groups[4] }
    }
}
