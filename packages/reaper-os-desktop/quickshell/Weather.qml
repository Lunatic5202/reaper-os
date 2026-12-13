// The weather for the dashboard, only once you name a town: nothing is
// asked of the network until then. The town is turned into a place once
// (Open-Meteo's geocoder) and kept in ~/.config/reaper-os/weather.json; the
// weather is fetched when the dashboard opens and the last look is more than
// 30 minutes old. Fahrenheit where the system's locale uses it.
//
// With a town named, the graveyard shows the weather too (Settings > Look,
// "weather in the graveyard"): rain, storms, fog and snow when it's like that
// outside. Then it's looked at every 30 minutes while the session runs, one
// small request, and never on a draining battery's still desktop.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "weather.js" as W

Singleton {
    id: wx
    property string town: ""
    property real lat: NaN
    property real lon: NaN
    property string state: ""          // "" no town | finding | looking | ok | failed | unknown
    property int temp: 0
    property int code: -1
    property bool isDay: true
    property real hi: NaN
    property real lo: NaN
    property real lookedAt: 0
    readonly property bool fahrenheit: Qt.locale().measurementSystem === Locale.ImperialUSSystem
    readonly property string kind: code >= 0 ? W.kind(code, isDay) : ""
    readonly property string word: code >= 0 ? W.word(code) : ""
    // For the graveyard: rain, storm, snow, fog or "" and how much of it.
    // An old look (no network for hours) stops showing, rather than rain forever.
    property bool stale: false
    readonly property bool shown: Look.weatherScene && town.length > 0 && code >= 0 && !stale
    readonly property var outside: shown ? W.sky(code) : ({ sky: "", amount: 0 })
    readonly property string sky: outside.sky
    readonly property real amount: outside.amount
    Timer {
        interval: 10 * 60 * 1000
        repeat: true
        triggeredOnStart: true
        running: Look.weatherScene && wx.town.length > 0
        onTriggered: wx.refresh(false)
    }

    readonly property string dir: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/reaper-os"
    FileView {
        id: conf
        path: wx.dir + "/weather.json"
        printErrors: false
        blockLoading: false
        onLoaded: {
            let v = null
            try { v = JSON.parse(text()) } catch (e) {}
            if (!v || typeof v.lat !== "number" || typeof v.lon !== "number") return
            wx.town = String(v.town || ""); wx.lat = v.lat; wx.lon = v.lon
        }
    }
    Process { id: save }
    function keep() {
        const json = JSON.stringify(town ? { town: town, lat: lat, lon: lon } : {})
        save.command = ["sh", "-c", 'mkdir -p "$1" && printf "%s\\n" "$2" > "$1/weather.json"', "sh", dir, json]
        save.running = true
    }

    function get(url, then) {
        const x = new XMLHttpRequest()
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return
            then(x.status === 200 ? x.responseText : null)
        }
        x.open("GET", url)
        x.send()
    }

    // A new town, or "" to stop showing the weather.
    function setTown(name) {
        name = (name || "").trim()
        if (!name.length) {
            town = ""; lat = NaN; lon = NaN; code = -1; state = ""
            keep(); return
        }
        state = "finding"
        get(W.geocodeUrl(name), t => {
            if (t === null) { state = "failed"; return }
            const p = W.place(t)
            if (!p) { state = "unknown"; return }
            town = p.town || name; lat = p.lat; lon = p.lon
            keep()
            refresh(true)
        })
    }
    function refresh(force) {
        if (!town.length || isNaN(lat) || state === "looking" || state === "finding") return
        if (!force && state === "ok" && Date.now() - lookedAt < 30 * 60 * 1000) return
        state = "looking"
        get(W.forecastUrl(lat, lon, fahrenheit), t => {
            const n = t === null ? null : W.now(t)
            if (!n) { state = "failed"; stale = Date.now() - lookedAt > 3 * 3600 * 1000; return }
            stale = false
            temp = n.temp; code = n.code; isDay = n.isDay; hi = n.hi; lo = n.lo
            lookedAt = Date.now()
            state = "ok"
        })
    }
}
