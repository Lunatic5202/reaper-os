// The graveyard by night and by day, and the change between them. Only the
// scene in force is drawn; while they change (a few seconds) both run and the
// day scene is dithered in or out over the night one by dither.frag.
// Plain QtQuick, so it can be previewed outside Quickshell.
import QtQuick

Item {
    id: dn
    property string share: "/usr/share/reaper-os"
    property var nightMeta: null
    property var dayMeta: null
    property var sprites: null
    property real parallax: 0
    property bool running: true
    property string mood: "idle"
    property bool day: false
    property int duration: 3200
    property real dayAmount: day ? 1 : 0            // 0 night .. 1 day
    Behavior on dayAmount { NumberAnimation { duration: dn.duration; easing.type: Easing.InOutSine } }
    readonly property bool changing: dayAmount > 0 && dayAmount < 1
    readonly property bool ready: (nightMeta !== null && dayAmount < 1) || (dayMeta !== null && dayAmount > 0)

    // One 12 fps clock for both scenes, so nothing jumps mid-change.
    property int tick: 0
    Timer {
        interval: Math.round(1000 / 12)
        repeat: true
        running: dn.running && dn.visible && dn.ready
        onTriggered: dn.tick = (dn.tick + 1) % (12 * 3600)
    }

    Scene {
        id: night
        anchors.fill: parent
        visible: dn.nightMeta !== null && (dn.dayAmount < 1 || dn.dayMeta === null)
        dir: dn.share + "/scene"
        companionDir: dn.share + "/companion"
        meta: dn.nightMeta
        sprites: dn.sprites
        parallax: dn.parallax
        running: dn.running
        mood: dn.mood
        ownClock: false
        tick: dn.tick
    }
    Scene {
        id: dayScene
        anchors.fill: parent
        visible: dn.dayMeta !== null && dn.dayAmount > 0
        dir: dn.share + "/scene-day"
        companionDir: dn.share + "/companion"
        meta: dn.dayMeta
        sprites: dn.sprites
        parallax: dn.parallax
        running: dn.running
        mood: dn.mood
        ownClock: false
        tick: dn.tick
        layer.enabled: dn.changing
        layer.effect: ShaderEffect {
            property real progress: dn.dayAmount
            property real cell: dayScene.k
            property size size: Qt.size(dayScene.width, dayScene.height)
            property point origin: Qt.point(dayScene.ox, dayScene.oy)
            fragmentShader: "dither.frag.qsb"
        }
    }
}
