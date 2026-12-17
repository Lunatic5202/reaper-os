// The power menu's face: gravestones in the grass, engraved lock, sleep,
// hibernate, log out, restart and shut down. Sleep and hibernate stand only
// where this computer can do them (canSleep, canHibernate). A candle burns on the one Enter will choose.
// Left and Right (or Tab) move it, Enter or a click chooses, Esc closes.
// As it opens (reveal 0 to 1) the stones rise out of the grass one after
// another; the candle glides from stone to stone.
// Pure QtQuick: SessionMenu.qml wires it up, so it can be previewed alone.
import QtQuick

FocusScope {
    id: panel
    // Fonts and text size from Look.qml, through the window that holds
    // this; plain monospace when it is shown on its own.
    property string fontFamily: "monospace"
    property real fontScale: 1
    property string titleFamily: fontFamily
    property real titleScale: fontScale
    // Pixel fonts have no bold, and a made-up one smears them.
    property bool fontBold: true
    property string dir: "/usr/share/reaper-os/session"
    property string barDir: "/usr/share/reaper-os/bar"
    property bool animate: true
    property int selected: 0
    property real reveal: 1            // 0 sunk .. 1 risen; SessionMenu.qml animates it
    signal chosen(string id)
    signal closed()

    // Screen pixels per art pixel: 3, or with fractional scaling the nearest
    // whole number of real pixels (3 at 125%), so every pixel stays even.
    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(3, Math.round(3 * d)) / d }
    property bool canSleep: true
    property bool canHibernate: false
    readonly property var items: [{ id: "lock", name: "lock" }]
        .concat(canSleep ? [{ id: "sleep", name: "sleep" }] : [])
        .concat(canHibernate ? [{ id: "hibernate", name: "hibernate" }] : [])
        .concat([{ id: "logout", name: "log out" }, { id: "restart", name: "restart" }, { id: "poweroff", name: "shut down" }])
    onItemsChanged: if (selected >= items.length) selected = 0
    function move(d) { selected = (selected + d + items.length) % items.length }

    width: row.width
    height: (14 + 32 + 12) * k
    focus: true
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab || event.key === Qt.Key_L) { move(1); event.accepted = true }
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab || event.key === Qt.Key_H) { move(-1); event.accepted = true }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { chosen(items[selected].id); event.accepted = true }
        else if (event.key === Qt.Key_Escape) { closed(); event.accepted = true }
    }

    property int flame: 0
    Timer { interval: 160; repeat: true; running: panel.animate && panel.visible; onTriggered: panel.flame = (panel.flame + 1) % 4 }

    // How far stone i has risen, 0..1: each starts a little after the last,
    // and the last is up when reveal reaches 1, however many stand.
    function risen(i) { return Math.max(0, Math.min(1, reveal * (1 + 0.2 * (items.length - 1)) - i * 0.2)) }
    // The candle glides between stones.
    property real candleX: selected * (24 + 14) * k
    Behavior on candleX { enabled: panel.animate; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    Item {
        // The candle on the chosen stone.
        z: 1
        x: Math.round(panel.candleX / panel.k) * panel.k + 8 * panel.k + panel.k / 2
        y: Math.round((1 - panel.risen(panel.selected)) * 46) * panel.k
        width: 7 * panel.k; height: 14 * panel.k
        clip: true
        visible: panel.reveal > 0.5
        Image {
            source: "file://" + panel.barDir + "/candle-lit.png"
            smooth: false
            width: sourceSize.width * panel.k; height: sourceSize.height * panel.k
            x: -panel.flame * 7 * panel.k
        }
    }

    Row {
        id: row
        spacing: 14 * panel.k
        Repeater {
            model: panel.items
            Item {
                id: slot
                required property var modelData
                required property int index
                readonly property bool current: index === panel.selected
                width: 24 * panel.k
                height: panel.height
                // The stone, rising out of the grass line at its foot.
                Item {
                    y: 0
                    width: 24 * panel.k
                    height: (14 + 32) * panel.k
                    clip: true
                    Image {
                        // The chosen stone stands an art pixel taller in the grass.
                        y: (slot.current ? 13 : 14) * panel.k + Math.round((1 - panel.risen(slot.index)) * 32) * panel.k
                        source: "file://" + panel.dir + "/stone-" + slot.modelData.id + ".png"
                        smooth: false
                        width: 24 * panel.k; height: 32 * panel.k
                        opacity: slot.current ? 1 : 0.72
                        Behavior on opacity { enabled: panel.animate; NumberAnimation { duration: 120 } }
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (14 + 32 + 2) * panel.k
                    text: slot.modelData.name
                    color: slot.current ? "#f7e6cc" : "#87776d"
                    font.family: panel.fontFamily; font.pixelSize: Math.round(14 * panel.fontScale); font.bold: panel.fontBold && (slot.current)
                    renderType: Text.NativeRendering
                    visible: panel.risen(slot.index) >= 1
                }
                HoverHandler { onHoveredChanged: if (hovered) panel.selected = slot.index }
                TapHandler { onTapped: panel.chosen(slot.modelData.id) }
            }
        }
    }
}
