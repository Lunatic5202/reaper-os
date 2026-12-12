// What plays when the lock opens: one short scene, a different kind of game
// each time, with the reaper as its lead. All of it is our own pixel art
// (art/cutin_art.py) at the scene's pixel size, moved in whole art pixels:
//
//   slash    a black band tears across, WELCOME BACK along it, his hood slides in
//   stage    STAGE CLEAR drops in letter by letter while he hops
//   banner   a dark banner fades in a pixel at a time: YOU LIVED
//   fight    READY? then GO!, over speed lines, with him squaring up
//   dialog   an old RPG text box types out that he woke up
//
// Plain QtQuick. LockView puts it over everything; LockScreen picks the scene
// and waits for it before letting go of the screens.
import QtQuick

Item {
    id: ci
    property string share: "/usr/share/reaper-os"
    property string scene: ""          // empty: nothing plays
    property string phase: "night"
    property date now: new Date()
    property int k: 2
    property int duration: 1400
    property real t: 0                  // 0..1 through the scene

    readonly property string dir: "file://" + share + "/lock/cutin/"
    readonly property string chars: " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!?.,:'-+"
    readonly property bool playing: scene.length > 0
    // The art is laid out on the scene's 480x270 canvas, centred on screen.
    readonly property int ox: Math.round((width - 480 * k) / 2)
    readonly property int oy: Math.round((height - 270 * k) / 2)

    // 0..1 for how far t is between a and b.
    function seg(a, b) { return Math.max(0, Math.min(1, (t - a) / (b - a))) }
    function out3(x) { return 1 - Math.pow(1 - x, 3) }
    // An art-pixel position, snapped so nothing ever sits between pixels.
    function px(v) { return Math.round(v) * k }

    visible: playing
    onSceneChanged: if (scene.length > 0) { t = 0; run.restart() } else run.stop()
    NumberAnimation { id: run; target: ci; property: "t"; from: 0; to: 1; duration: ci.duration }

    component Big: PixelText {
        sheet: ci.dir + "big.png"; chars: ci.chars; cellW: 13; cellH: 17; k: ci.k
    }
    component Mid: PixelText {
        sheet: ci.dir + "mid.png"; chars: ci.chars; cellW: 6; cellH: 8; k: ci.k
    }
    // A strip of the dark banner, dithered top and bottom, across the screen.
    component Band: Item {
        width: ci.width; height: 56 * ci.k
        Item {
            width: Math.ceil(ci.width / ci.k); height: 56; scale: ci.k; transformOrigin: Item.TopLeft
            Image { anchors.fill: parent; source: ci.dir + "band.png"; fillMode: Image.Tile; smooth: false }
        }
    }
    // The reaper from his companion sheets, a mood and a frame.
    component Sprite: Item {
        property string mood: "excited"
        property int frames: 8
        property int fps: 10
        readonly property int frame: Math.floor(ci.t * ci.duration / 1000 * fps) % frames
        width: 72 * ci.k; height: 60 * ci.k; clip: true
        Image {
            source: "file://" + ci.share + "/companion/reaper-" + parent.mood + ".png"
            smooth: false
            width: sourceSize.width * ci.k; height: sourceSize.height * ci.k
            x: -parent.frame * 72 * ci.k
        }
    }

    Item {
        id: art
        x: ci.ox; y: ci.oy
        width: 480 * ci.k; height: 270 * ci.k

        // -- slash ---------------------------------------------------------
        Item {
            visible: ci.scene === "slash"
            anchors.fill: parent
            // The band wipes in from the left and away to the right.
            Item {
                readonly property real cut: ci.seg(0.84, 1)
                x: ci.px(480 * cut)
                width: ci.px(480 * ci.out3(ci.seg(0, 0.16)) - 480 * cut)
                height: parent.height
                clip: true
                Image {
                    x: -parent.x
                    width: 480 * ci.k; height: 270 * ci.k
                    source: ci.dir + "slash.png"; smooth: false
                }
            }
            Image {
                width: 148 * ci.k; height: 128 * ci.k
                x: ci.px(480 - 148 - 16 + 180 * (1 - ci.out3(ci.seg(0.06, 0.26))))
                y: ci.px(270 - 128 + 140 * ci.seg(0.8, 0.96))
                source: ci.dir + "portrait.png"; smooth: false
            }
        }

        // -- stage clear ---------------------------------------------------
        Item {
            visible: ci.scene === "stage"
            anchors.fill: parent
            readonly property real gone: ci.seg(0.86, 1)
            Band {
                x: -ci.ox; y: ci.px(104)
                opacity: 1 - parent.gone
            }
            Repeater {
                model: "STAGE CLEAR".length
                delegate: Big {
                    required property int index
                    readonly property real drop: ci.seg(0.04 + index * 0.035, 0.16 + index * 0.035)
                    // falls, overshoots a little, settles: whole pixels only
                    readonly property real fall: drop < 0.7 ? -60 * (1 - drop / 0.7) : -3 * Math.sin((drop - 0.7) / 0.3 * Math.PI)
                    text: "STAGE CLEAR".charAt(index)
                    row: 2
                    x: ci.px(240 - 11 * 6.5 + index * 13)
                    y: ci.px(112 + fall - 120 * parent.gone)
                    visible: drop > 0
                }
            }
            Mid {
                anchors.horizontalCenter: parent.horizontalCenter
                y: ci.px(136)
                text: "SOULS 001   TIME " + Qt.formatDateTime(ci.now, "hh:mm")
                visible: ci.t > 0.5 && ci.t < 0.86
            }
            Sprite {
                mood: "excited"
                x: ci.px(240 - 36 - 110)
                y: ci.px(98 - 6 * Math.abs(Math.sin(ci.t * Math.PI * 4)) + 200 * parent.gone)
            }
        }

        // -- banner ----------------------------------------------------------
        Item {
            id: banner
            visible: ci.scene === "banner"
            anchors.fill: parent
            readonly property real shown: ci.seg(0, 0.28) * (1 - ci.seg(0.78, 1))
            layer.enabled: visible && shown < 1
            layer.effect: DitherEffect { progress: banner.shown; cell: ci.k; axis: Qt.point(0, 0) }
            Band { x: -ci.ox; y: ci.px(107) }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: ci.px(126)
                // the words open out a pixel at a time, slowly
                spacing: ci.px(3 * ci.seg(0.1, 0.9))
                Repeater {
                    model: "YOU LIVED".length
                    delegate: Big { required property int index; text: "YOU LIVED".charAt(index); row: 2 }
                }
            }
        }

        // -- fight -----------------------------------------------------------
        Item {
            visible: ci.scene === "fight"
            anchors.fill: parent
            readonly property real gone: ci.seg(0.86, 1)
            Item {
                x: 0; y: ci.px(115); width: parent.width; height: 40 * ci.k
                clip: true
                opacity: 1 - parent.gone
                Repeater {
                    model: 2
                    delegate: Image {
                        required property int index
                        width: 480 * ci.k; height: 40 * ci.k
                        x: ci.px((index * 480 - (ci.t * 900) % 480))
                        source: ci.dir + "speed.png"; smooth: false
                    }
                }
            }
            Big {
                text: "READY?"
                row: 0
                x: ci.px(240 - 39 + 300 * (1 - ci.out3(ci.seg(0, 0.14))) - 400 * ci.seg(0.4, 0.48))
                y: ci.px(127)
                visible: ci.t < 0.48
            }
            Big {
                readonly property real hit: ci.seg(0.46, 0.56)
                text: "GO!"
                row: 1
                x: ci.px(240 - 19 + (hit < 1 ? [3, -3, 2, -1, 0][Math.floor(hit * 5)] : 0))
                y: ci.px(127 - 160 * parent.gone)
                visible: ci.t >= 0.46
            }
            Sprite {
                mood: "alert"
                x: ci.px(40 - 120 * (1 - ci.out3(ci.seg(0.02, 0.2))) - 160 * parent.gone)
                y: ci.px(102)
            }
        }

        // -- dialog ----------------------------------------------------------
        Item {
            visible: ci.scene === "dialog"
            anchors.fill: parent
            readonly property string first: "THE REAPER WAKES UP!"
            readonly property string second: ci.phase === "day" ? "THE DAY IS YOURS."
                                           : ci.phase === "dawn" ? "A NEW DAY BEGINS."
                                           : ci.phase === "dusk" ? "THE EVENING IS YOURS."
                                           : "THE NIGHT IS YOURS."
            readonly property int typed: Math.floor(ci.seg(0.06, 0.62) * (first.length + second.length))
            Item {
                id: box
                width: 232 * ci.k; height: 44 * ci.k
                x: ci.px(240 - 116)
                y: ci.px(196 + 120 * ci.seg(0.86, 1) - 0 * 1)
                visible: ci.t > 0.02
                PixelFrame { k: ci.k }
                Sprite {
                    mood: "excited"
                    x: ci.px(-6); y: ci.px(-24)
                }
                Mid {
                    x: ci.px(64); y: ci.px(10)
                    text: parent.parent.first.slice(0, parent.parent.typed)
                }
                Mid {
                    x: ci.px(64); y: ci.px(24)
                    row: 3
                    text: parent.parent.second.slice(0, Math.max(0, parent.parent.typed - parent.parent.first.length))
                }
                Image {
                    x: ci.px(232 - 14); y: ci.px(33 + (Math.floor(ci.t * 8) % 2))
                    width: 7 * ci.k; height: 5 * ci.k
                    source: ci.dir + "arrow.png"; smooth: false
                    visible: ci.t > 0.64
                }
            }
        }
    }
}
