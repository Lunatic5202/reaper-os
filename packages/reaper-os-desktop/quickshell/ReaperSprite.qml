// The reaper himself, drawn from his sprite sheets at a whole-pixel scale:
// one sheet per mood, frames side by side, timing from companion/reaper.json.
import QtQuick

Item {
    id: s
    property string dir: "/usr/share/reaper-os/companion"
    property var meta: ({ cell: [72, 60], moods: { idle: { frames: 16, fps: 6 } } })
    property string mood: "idle"
    property real k: 2
    property bool playing: true
    readonly property var m: (meta.moods && meta.moods[mood]) || { frames: 1, fps: 1 }
    property int frame: 0
    width: meta.cell[0] * k
    height: meta.cell[1] * k
    clip: true
    onMoodChanged: frame = 0
    Timer {
        interval: Math.round(1000 / Math.max(1, s.m.fps))
        repeat: true
        running: s.playing && s.visible
        onTriggered: s.frame = (s.frame + 1) % Math.max(1, s.m.frames)
    }
    Image {
        source: "file://" + s.dir + "/reaper-" + s.mood + ".png"
        smooth: false
        x: -s.frame * s.meta.cell[0] * s.k
        width: sourceSize.width * s.k
        height: sourceSize.height * s.k
    }
}
