// Bluetooth devices that tell their battery (headphones, earbuds, a mouse),
// for the whole desktop. BtBattery.qml fills it from BlueZ when this
// quickshell has its Bluetooth module; otherwise it stays empty and nothing
// shows. Quick settings put the level beside the device's name, and when one
// drops to 15% a notification says so, once, until it's charged past 30%.
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: gear
    // [{ name, battery }] with battery in whole percent.
    property var devices: []
    property var warned: ({})
    readonly property int low: 15
    function level(name) {
        const d = devices.find(x => x.name === name)
        return d ? d.battery : -1
    }
    function seen(list) {
        devices = list
        const w = Object.assign({}, warned)
        for (const d of list) {
            if (d.battery <= low && !w[d.name]) {
                w[d.name] = true
                Quickshell.execDetached(["notify-send", "-a", "Reaper OS", "-i", "battery-low", d.name + " is at " + d.battery + "%",
                                         "Charge it soon; it'll go quiet before long."])
            } else if (d.battery >= 30 && w[d.name]) delete w[d.name]
        }
        for (const n in w) if (!list.some(d => d.name === n)) delete w[n]
        warned = w
    }
}
