// Reads which connected Bluetooth devices report a battery, straight from
// BlueZ (no polling: it follows BlueZ's own changes), into Gear.qml.
// shell.qml builds this only when quickshell has its Bluetooth module.
import QtQuick
import Quickshell
import Quickshell.Bluetooth

Scope {
    readonly property var list: Bluetooth.devices.values
        .filter(d => d.connected && d.batteryAvailable)
        .map(d => ({ name: d.name || d.deviceName || "A Bluetooth device", battery: Math.round(d.battery * 100) }))
    onListChanged: Gear.seen(list)
    Component.onCompleted: Gear.seen(list)
}
