// Keep awake: while on, the screen doesn't dim, lock or sleep on its own
// (hypridle honours the inhibitor). Off again at each login, so it can't be
// left on by mistake for days.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: awake
    property bool on: false
    function toggle() { on = !on }

    Process {
        running: awake.on
        command: ["systemd-inhibit", "--what=idle:sleep", "--who=Reaper OS", "--why=Keep awake is on", "--mode=block", "sleep", "infinity"]
    }
}
