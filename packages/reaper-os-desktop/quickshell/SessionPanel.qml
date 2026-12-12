// The power menu's face: four gravestones in the grass, engraved lock, log
// out, restart and shut down. A candle burns on the one Enter will choose.
// Left and Right (or Tab) move it, Enter or a click chooses, Esc closes.
// Pure QtQuick: SessionMenu.qml wires it up, so it can be previewed alone.
import QtQuick

FocusScope {
    id: panel
    property string dir: "/usr/share/reaper-os/session"
    property string barDir: "/usr/share/reaper-os/bar"
    property bool animate: true
    property int selected: 0
    signal chosen(string id)
    signal closed()

    readonly property int k: 3
    readonly property var items: [
        { id: "lock", name: "lock" },
        { id: "logout", name: "log out" },
        { id: "restart", name: "restart" },
        { id: "poweroff", name: "shut down" }
    ]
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
                // The candle on the chosen stone.
                Item {
                    visible: slot.current
                    x: 8 * panel.k + panel.k / 2
                    y: (current ? 0 : 1) * panel.k
                    width: 7 * panel.k; height: 14 * panel.k
                    clip: true
                    Image {
                        source: "file://" + panel.barDir + "/candle-lit.png"
                        smooth: false
                        width: sourceSize.width * panel.k; height: sourceSize.height * panel.k
                        x: -panel.flame * 7 * panel.k
                    }
                }
                Image {
                    // The chosen stone stands an art pixel taller in the grass.
                    y: (slot.current ? 13 : 14) * panel.k
                    source: "file://" + panel.dir + "/stone-" + slot.modelData.id + ".png"
                    smooth: false
                    width: 24 * panel.k; height: 32 * panel.k
                    opacity: slot.current ? 1 : 0.72
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (14 + 32 + 2) * panel.k
                    text: slot.modelData.name
                    color: slot.current ? "#f7e6cc" : "#87776d"
                    font.family: "monospace"; font.pixelSize: 14; font.bold: slot.current
                    renderType: Text.NativeRendering
                }
                HoverHandler { onHoveredChanged: if (hovered) panel.selected = slot.index }
                TapHandler { onTapped: panel.chosen(slot.modelData.id) }
            }
        }
    }
}
