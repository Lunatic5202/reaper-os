// The reaper's bond with you. He's wary for the first week, used to you after
// that, and an old friend after a month: then he's glad to see you once a
// day, when you log in or unlock. The graveyard keeps it too: a candle for
// every hourglass that ran out and a flower for every few days you've been
// here, in places that are this computer's own.
//
// One small file, ~/.local/state/reaper-os/bond.json, looked at once an hour.
// Nothing goes online. Settings > About can make him forget you.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "bond.js" as B

Singleton {
    id: bond
    property var data: null
    readonly property bool ready: data !== null
    readonly property int days: data ? data.days : 0
    readonly property int stage: data ? B.stage(data.days) : 0
    readonly property int candles: data ? data.candles : 0
    readonly property int flowers: data ? B.flowers(data, 1000) : 0
    readonly property int seed: data ? data.seed : 0
    readonly property string known: data ? B.known(data.days) + " " + B.standing(data.days) : ""
    signal arrived()

    readonly property string dir: Mode.stateDir
    FileView {
        id: file
        path: bond.dir + "/bond.json"
        printErrors: false
        blockLoading: false
        onLoaded: bond.begin(B.read(text()))
        onLoadFailed: bond.begin(null)
    }
    property bool begun: false
    function begin(b) {
        if (begun) return
        begun = true
        data = B.visit(b || B.fresh(new Date()), new Date())
        keep()
        arrived()
    }
    Process { id: save }
    function keep() {
        save.command = ["sh", "-c", 'mkdir -p "$1" && printf "%s\\n" "$2" > "$1/bond.json.new" && mv "$1/bond.json.new" "$1/bond.json"',
                        "sh", dir, JSON.stringify(data)]
        save.running = true
    }

    // An hourglass ran out. Returns how many have today (0 before the bond is read).
    function candle() {
        if (!data) return 0
        data = B.lit(data, new Date())
        keep()
        return data.candlesToday
    }
    // True once a day for an old friend; the reaper then waves.
    function greet() {
        const now = new Date()
        if (!data || !B.greets(data, now)) return false
        data = Object.assign({}, data, { greeted: B.dayOf(now) })
        keep()
        return true
    }
    // Start over, as if he'd never met you.
    function forget() {
        data = B.fresh(new Date())
        keep()
    }

    Timer {
        interval: 60 * 60 * 1000
        repeat: true
        running: bond.ready
        onTriggered: { bond.data = B.visit(bond.data, new Date()); bond.keep() }
    }
}
