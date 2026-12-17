// The graveyard at night, dawn, day and dusk, and the change between them.
// Only the scene in force is loaded; while one changes into the next (a few
// seconds) both run and the new one is dithered in over the old by
// dither.frag. Plain QtQuick, so it can be previewed outside Quickshell.
import QtQuick

Item {
    id: dn
    property string share: "/usr/share/reaper-os"
    // scene.json for each time of day; a missing twilight falls back to night or day.
    property var nightMeta: null
    property var dayMeta: null
    property var duskMeta: null
    property var dawnMeta: null
    property var sprites: null
    property real parallax: 0
    property bool running: true
    property bool showReaper: true
    property string mood: "idle"
    property int candles: 0          // keepsakes on the hill (Bond.qml)
    property int flowers: 0
    property int keepsakeSeed: 0
    property bool lantern: false
    property bool snow: false
    property string season: "autumn"   // Scene.qml: the graveyard's season
    property string weather: ""          // Scene.qml: the weather outside
    property real weatherAmount: 1
    property bool flashes: true
    property bool day: false
    property string phase: day ? "day" : "night"    // night | dawn | day | dusk
    property int duration: 3200
    // Every layer is drawn one texel per art pixel, then the one picture is
    // blown up to the screen without smoothing: the same pixels on screen,
    // a tenth of the drawing, which matters most with no graphics card.
    property bool lowRes: true
    // Real pixels per logical pixel: 1.5 with fractional scaling at 150%.
    // The window's own figure first; on Wayland the screen may report 2 for
    // a 1.5 scale. Read again when the window moves to another screen.
    property real dpr: {
        const s = Screen.devicePixelRatio
        const w = dn.Window.window
        const r = w && w.devicePixelRatio > 0 ? w.devicePixelRatio : s
        return Math.max(1, r || 1)
    }

    readonly property var dirs: ({ night: "/scene", day: "/scene-day", dusk: "/scene-dusk", dawn: "/scene-dawn" })
    function metaOf(p) {
        return p === "night" ? nightMeta : p === "day" ? dayMeta : p === "dusk" ? duskMeta : dawnMeta
    }
    // The phase we can draw: twilight without its files shows the nearer of night or day.
    function usable(p) {
        if (metaOf(p) !== null) return p
        if (p === "dawn") return nightMeta !== null ? "night" : "day"
        if (p === "dusk") return dayMeta !== null ? "day" : "night"
        return p
    }

    // `under` is fully drawn; `over` dithers in on top of it by `amount`.
    property string under: "night"
    property string over: "night"
    property real amount: 1
    readonly property bool changing: amount < 1
    readonly property bool ready: metaOf(under) !== null
    property bool started: false
    Component.onCompleted: { started = true; settle() }
    onPhaseChanged: change()
    onNightMetaChanged: settle()
    onDayMetaChanged: settle()
    onDuskMetaChanged: settle()
    onDawnMetaChanged: settle()
    // Files arriving at start-up don't fade; they just show.
    function settle() { if (!changing) { under = usable(phase); over = under } }
    function change() {
        if (!started) return
        const next = usable(phase)
        if (next === over) return
        // Mid-change, whichever scene is nearer to showing goes underneath.
        if (changing && amount >= 0.5) under = over
        over = next
        fade.stop()
        amount = 0
        fade.start()
    }
    NumberAnimation {
        id: fade
        target: dn; property: "amount"; to: 1
        duration: dn.duration
        easing.type: Easing.InOutSine
        onFinished: dn.under = dn.over
    }

    // One 12 fps clock for every scene, so nothing jumps mid-change.
    property int tick: 0
    // A strike of lightning, the same frame Scene.qml lights the sky.
    signal struck()
    readonly property bool striking: weather === "storm" && flashes && running && tick % 137 === 0
    onStrikingChanged: if (striking) struck()
    Timer {
        interval: Math.round(1000 / 12)
        repeat: true
        running: dn.running && dn.visible && dn.ready
        onTriggered: dn.tick = (dn.tick + 1) % (12 * 3600)
    }

    Repeater {
        model: ["night", "dawn", "day", "dusk"]
        Loader {
            id: slot
            required property string modelData
            readonly property bool isOver: dn.changing && modelData === dn.over
            anchors.fill: parent
            active: dn.metaOf(modelData) !== null && (modelData === dn.under || isOver)
            z: isOver ? 1 : 0
            // Drawn in the screen's own pixels and shrunk back, so with
            // fractional scaling (1.25, 1.5) every art pixel still covers a
            // whole number of real pixels instead of alternating 4 and 5.
            sourceComponent: Item {
              id: box
              Item {
                // Starts on the art's own grid and is whole art pixels wide
                // and high, so each texel is exactly one art pixel.
                readonly property int padX: (scene.k - scene.ox % scene.k) % scene.k
                readonly property int padY: (scene.k - scene.oy % scene.k) % scene.k
                x: -padX / dn.dpr
                y: -padY / dn.dpr
                width: Math.ceil((scene.width + padX) / scene.k) * scene.k
                height: Math.ceil((scene.height + padY) / scene.k) * scene.k
                scale: 1 / dn.dpr
                transformOrigin: Item.TopLeft
                layer.enabled: dn.lowRes && !slot.isOver
                layer.smooth: false
                layer.textureSize: Qt.size(width / scene.k, height / scene.k)
              Scene {
                id: scene
                x: parent.padX
                y: parent.padY
                // The last texel at an edge reaches past the screen; it shows
                // the art pixel that the screen's last pixels are part of.
                clip: !dn.lowRes
                width: box.width * dn.dpr
                height: box.height * dn.dpr
                dir: dn.share + dn.dirs[slot.modelData]
                companionDir: dn.share + "/companion"
                meta: dn.metaOf(slot.modelData)
                sprites: dn.sprites
                showReaper: dn.showReaper
                parallax: dn.parallax
                running: dn.running
                mood: dn.mood
                candles: dn.candles
                flowers: dn.flowers
                keepsakeSeed: dn.keepsakeSeed
                lantern: dn.lantern
                snow: dn.snow
                season: dn.season
                weather: dn.weather
                weatherAmount: dn.weatherAmount
                flashes: dn.flashes
                ownClock: false
                tick: dn.tick
                layer.enabled: slot.isOver
                layer.textureSize: Qt.size(scene.width, scene.height)
                layer.effect: DitherEffect {
                    progress: dn.amount
                    cell: scene.k
                    origin: Qt.point(scene.ox, scene.oy)
                    axis: Qt.point(0.5, 0)
                }
              }
              }
            }
        }
    }
}
