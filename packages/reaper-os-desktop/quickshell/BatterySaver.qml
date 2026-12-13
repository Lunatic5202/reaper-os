// The battery, looked after: on a laptop running on battery, power saver
// comes on by itself at 20% with a notification, a critical one comes at 10%
// (it gets through Quiet and Focus), and plugging in puts the power mode back
// to what it was, unless you changed it meanwhile. Straight from UPower and
// power-profiles-daemon, so it works without the reaper companion. A desktop
// with no battery does nothing here. REAPER_BATTERY_SAVER=0 turns it off.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.UPower

Singleton {
    id: bs
    readonly property bool enabled: Quickshell.env("REAPER_BATTERY_SAVER") !== "0"
    readonly property var dev: UPower.displayDevice
    readonly property bool laptop: !!dev && dev.ready && dev.isLaptopBattery
    // Charge in percent, from the energy figures where UPower gives them.
    readonly property int level: {
        if (!laptop) return -1
        if (dev.energyCapacity > 0) return Math.round(100 * dev.energy / dev.energyCapacity)
        return Math.round(dev.percentage <= 1 ? dev.percentage * 100 : dev.percentage)
    }
    readonly property bool draining: laptop && UPower.onBattery
    property bool warned: false         // the 20% step has run on this discharge
    property bool urged: false          // the 10% one has
    property bool switched: false       // power saver is on because of us
    property var before: PowerProfile.Balanced

    function notify(title, body, critical) {
        Quickshell.execDetached(["notify-send", "--app-name", "Reaper OS", "--icon", "reaper-os",
                                 "-u", critical ? "critical" : "normal", title, body])
    }
    function check() {
        if (!enabled || !laptop) return
        if (!draining) {
            if (switched && PowerProfiles.profile === PowerProfile.PowerSaver) PowerProfiles.profile = before
            switched = false; warned = false; urged = false
            return
        }
        if (level < 0) return
        if (level <= 20 && !warned) {
            warned = true
            if (PowerProfiles.profile !== PowerProfile.PowerSaver) {
                before = PowerProfiles.profile
                PowerProfiles.profile = PowerProfile.PowerSaver
                switched = true
                notify("Battery at " + level + "%", "Power saver is on until you plug in.", false)
            } else {
                notify("Battery at " + level + "%", "Power saver was already on.", false)
            }
        }
        if (level <= 10 && !urged) {
            urged = true
            notify("Battery at " + level + "%", "Plug in soon, or save what you're working on.", true)
        }
    }
    onLevelChanged: check()
    onDrainingChanged: check()
    Component.onCompleted: check()
}
