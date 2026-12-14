// What plays when the lock opens: one short scene, a different kind of game
// each time, with the reaper in the lead. All of it is our own pixel art
// (art/cutin_art.py) at the scene's pixel size. It runs at 24 frames a second
// in held frames, the way pixel games animate, with hit frames and shake:
//
//   slash    a cut across the screen, a flash, the world splits open on his
//            eyes, WELCOME BACK slams in letter by letter
//   stage    STAGE CLEAR drops in with sparks, fireworks, a score, him hopping
//   banner   the world dims a pixel at a time; YOU LIVED, slow, embers rising
//   fight    REAPER VS THE LOCK, READY? GO!, one slash, its health drains: K.O.
//   battle   an RPG battle: a wild lock appears, he uses slash, it breaks open
//
// Plain QtQuick. LockView puts it over everything and hands it the graveyard
// to split; LockScreen picks the scene and lets go when `finished` fires.
import QtQuick

Item {
    id: ci
    property string share: "/usr/share/reaper-os"
    property string scene: ""           // empty: nothing plays
    property string phase: "night"
    property date now: new Date()
    property real k: 2
    property Item backdrop: null        // the graveyard, for the slash to split
    property bool manual: false         // art/preview-cutins.py sets t itself
    signal finished()

    // Each scene's length in frames at 24 a second.
    readonly property var lengths: ({ slash: 50, stage: 52, banner: 58, fight: 66, battle: 68 })
    readonly property int frames: lengths[scene] || 48
    property real t: 0                  // 0..1 through the scene
    readonly property int fr: Math.floor(t * frames)   // the held frame we're on

    readonly property string dir: "file://" + share + "/lock/cutin/"
    readonly property string chars: " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!?.,:'-+"
    readonly property bool playing: scene.length > 0
    readonly property int ox: Math.round((width - 480 * k) / 2)
    readonly property int oy: Math.round((height - 270 * k) / 2)

    // 0..1 for how far the held frame is between frames a and b.
    function seg(a, b) { return Math.max(0, Math.min(1, (fr - a) / Math.max(1, b - a))) }
    function out3(x) { return 1 - Math.pow(1 - x, 3) }
    function px(v) { return Math.round(v) * k }
    // Screen shake: each hit frame kicks the screen and it settles in a few frames.
    readonly property var kick: [4, -3, 2, -2, 1, 0]
    function shakeFrom(hits) {
        let s = 0
        for (const h of hits) {
            const d = fr - h
            if (d >= 0 && d < kick.length) s += kick[d]
        }
        return s
    }
    // A number that looks random but is the same every run, for sparks.
    function hash(n) { const x = Math.sin(n * 127.1) * 43758.5453; return x - Math.floor(x) }

    visible: playing
    onSceneChanged: {
        if (scene.length > 0) {
            t = 0
            if (backdrop) { top.scheduleUpdate(); bottom.scheduleUpdate() }
            if (!manual) run.restart()
        } else {
            run.stop()
        }
    }
    NumberAnimation {
        id: run; target: ci; property: "t"; from: 0; to: 1
        duration: Math.round(ci.frames * 1000 / 24)
        onFinished: ci.finished()
    }

    // -- pieces ------------------------------------------------------------
    component Mid: PixelText {
        sheet: ci.dir + "mid.png"; chars: ci.chars; cellW: 6; cellH: 8; k: ci.k
    }
    component Big: PixelText {
        sheet: ci.dir + "big.png"; chars: ci.chars; cellW: 13; cellH: 17; k: ci.k
    }
    // Huge letters that arrive one at a time from an offset and land hard.
    component Slam: Item {
        id: sl
        property string text: ""
        property int tone: 0            // huge.png rows: bone, ember, gold, ink-on-red
        property int at: 0              // the frame the first letter lands
        property int gap: 2             // frames between letters
        property int travel: 3          // frames each letter takes to arrive
        property point from: Qt.point(-40, -20)
        property int spacing: 0         // art pixels between letters, on top of the advance
        property int flashTone: -1      // a tone to blink to on the landing frame
        readonly property int adv: 25
        width: (text.length * adv + (text.length - 1) * spacing + 3) * ci.k
        height: 36 * ci.k
        Repeater {
            model: sl.text.length
            delegate: Image {
                required property int index
                readonly property int land: sl.at + index * sl.gap
                readonly property real u: ci.seg(land - sl.travel, land)
                readonly property int c: Math.max(0, ci.chars.indexOf(sl.text.charAt(index)))
                readonly property int row: ci.fr === land && sl.flashTone >= 0 ? sl.flashTone : sl.tone
                visible: ci.fr >= land - sl.travel && sl.text.charAt(index) !== " "
                x: ci.px(index * (sl.adv + sl.spacing) + sl.from.x * Math.pow(1 - u, 2))
                y: ci.px(sl.from.y * Math.pow(1 - u, 2))
                width: 28 * ci.k; height: 36 * ci.k
                source: ci.dir + "huge.png"
                sourceClipRect: Qt.rect(c * 28, row * 36, 28, 36)
                smooth: false
            }
        }
    }
    // A strip of the dark banner across the screen.
    component Band: Item {
        width: ci.width; height: 56 * ci.k
        Item {
            width: Math.ceil(ci.width / ci.k); height: 56; scale: ci.k; transformOrigin: Item.TopLeft
            Image { anchors.fill: parent; source: ci.dir + "band.png"; fillMode: Image.Tile; smooth: false }
        }
    }
    // The reaper from his companion sheets.
    component Sprite: Item {
        property string mood: "excited"
        property int count: 8
        property int every: 2           // held frames per sprite frame
        width: 72 * ci.k; height: 60 * ci.k; clip: true
        Image {
            source: "file://" + ci.share + "/companion/reaper-" + parent.mood + ".png"
            smooth: false
            width: sourceSize.width * ci.k; height: sourceSize.height * ci.k
            x: -(Math.floor(ci.fr / parent.every) % parent.count) * 72 * ci.k
        }
    }
    // A frame from a sheet laid out side by side.
    component Cel: Image {
        property int cw: 0
        property int ch: 0
        property int cel: 0
        width: cw * ci.k; height: ch * ci.k
        sourceClipRect: Qt.rect(cel * cw, 0, cw, ch)
        smooth: false
    }
    // A burst of sparks at a point (art pixels) on a frame.
    component Burst: Item {
        id: bu
        property int at: 0
        property real cx: 0
        property real cy: 0
        property int seed: 1
        property int count: 6
        property real reach: 18
        visible: ci.fr >= at && ci.fr < at + 8
        Repeater {
            model: bu.count
            delegate: Cel {
                required property int index
                readonly property int age: ci.fr - bu.at
                readonly property real ang: (index / bu.count + ci.hash(bu.seed + index) * 0.3) * Math.PI * 2
                readonly property real dist: bu.reach * (0.6 + 0.4 * ci.hash(bu.seed * 3 + index)) * ci.out3(Math.min(1, age / 6))
                source: ci.dir + "sparks.png"; cw: 7; ch: 7
                cel: Math.max(0, Math.min(3, Math.floor(age / 2)))
                x: ci.px(bu.cx - 3 + Math.cos(ang) * dist)
                y: ci.px(bu.cy - 3 + Math.sin(ang) * dist + age * age * 0.12)
            }
        }
    }

    // Everything fades out a pixel at a time over the last frames.
    readonly property real fadeOut: 1 - seg(frames - 6, frames)
    layer.enabled: playing && fadeOut < 1
    layer.effect: DitherEffect { progress: ci.fadeOut; cell: ci.k; axis: Qt.point(0, 0) }

    // =====================================================================
    // slash
    // =====================================================================
    Item {
        id: slash
        visible: ci.scene === "slash"
        anchors.fill: parent
        readonly property int sh: ci.shakeFrom([3, 14, 28, 33, 42])
        readonly property real open: ci.out3(ci.seg(5, 10)) * (1 - ci.seg(40, 42))
        readonly property int gapPx: Math.round(84 * open)

        // behind the split: red, with streaks racing past
        Rectangle {
            anchors.fill: parent
            color: "#8f3c29"
            visible: slash.gapPx > 0
            Item {
                anchors.fill: parent; clip: true
                Repeater {
                    model: 3
                    delegate: Image {
                        required property int index
                        width: 480 * ci.k; height: 40 * ci.k
                        x: ci.ox + ci.px(-((ci.fr * 22 + index * 160) % 960) + 480)
                        y: ci.oy + ci.px(50 + index * 72)
                        source: ci.dir + "speed.png"; smooth: false
                    }
                }
            }
            // his eyes, in the middle of the gap: narrowed, then open
            Item {
                x: ci.ox; y: ci.oy + ci.px(135 - 48)
                width: 480 * ci.k; height: 96 * ci.k
                clip: true
                Image {
                    width: 480 * ci.k; height: 192 * ci.k
                    y: ci.fr >= 14 ? -96 * ci.k : 0
                    source: ci.dir + "eyes.png"; smooth: false
                }
            }
        }
        // the graveyard, split at the middle, halves thrown apart
        ShaderEffectSource {
            id: top
            sourceItem: ci.backdrop
            live: false
            sourceRect: Qt.rect(0, 0, ci.width, ci.height / 2)
            width: ci.width; height: ci.height / 2
            x: ci.px(slash.sh)
            y: -ci.px(slash.gapPx)
            visible: ci.backdrop !== null && slash.gapPx > 0
        }
        ShaderEffectSource {
            id: bottom
            sourceItem: ci.backdrop
            live: false
            sourceRect: Qt.rect(0, ci.height / 2, ci.width, ci.height / 2)
            width: ci.width; height: ci.height / 2
            x: -ci.px(slash.sh)
            y: ci.height / 2 + ci.px(slash.gapPx)
            visible: ci.backdrop !== null && slash.gapPx > 0
        }
        // rust edges along the tear
        Rectangle { visible: slash.gapPx > 0; width: ci.width; height: 2 * ci.k; color: "#c7582e"; y: Math.round(ci.height / 2) - ci.px(slash.gapPx) }
        Rectangle { visible: slash.gapPx > 0; width: ci.width; height: 2 * ci.k; color: "#c7582e"; y: Math.round(ci.height / 2) + ci.px(slash.gapPx) - 2 * ci.k }

        // the first cut: a bone line drawn across in three frames
        Item {
            visible: ci.fr < 5
            x: ci.ox; y: ci.oy
            width: ci.px(480 * ci.seg(0, 3)); height: 270 * ci.k
            clip: true
            Image { width: 480 * ci.k; height: 270 * ci.k; source: ci.dir + "cutline.png"; smooth: false }
        }
        // hit frames: one of rust, one of ink, and again when it closes
        Rectangle { anchors.fill: parent; color: "#c7582e"; visible: ci.fr === 3 || ci.fr === 41 }
        Rectangle { anchors.fill: parent; color: "#0b0a0d"; visible: ci.fr === 4 || ci.fr === 42 }

        Item {
            x: ci.ox + ci.px(slash.sh); y: ci.oy
            width: 480 * ci.k; height: 270 * ci.k
            visible: ci.fr < 41
            Slam {
                text: "WELCOME"; tone: 3; flashTone: 0
                at: 16; gap: 2; from: Qt.point(-60, -24)
                x: ci.px(240 - 88 - 70); y: ci.px(135 - 48 - 34)
            }
            Slam {
                text: "BACK"; tone: 1; flashTone: 0
                at: 30; gap: 1; travel: 2; from: Qt.point(80, 24)
                x: ci.px(240 - 50 + 60); y: ci.px(135 + 48 - 2)
            }
            Burst { at: 28; cx: 240 + 88 - 70; cy: 135 - 48 - 14; seed: 4; count: 7; reach: 22 }
            Burst { at: 33; cx: 240 - 50 + 60 + 100; cy: 135 + 48 + 16; seed: 9; count: 7; reach: 22 }
        }
    }

    // =====================================================================
    // stage clear
    // =====================================================================
    Item {
        id: stage
        visible: ci.scene === "stage"
        anchors.fill: parent
        readonly property int sh: ci.shakeFrom([26])
        readonly property int lastLand: 6 + 10 * 2
        Item {
            x: ci.ox; y: ci.oy + ci.px(stage.sh)
            width: 480 * ci.k; height: 270 * ci.k
            // fireworks in the sky
            Burst { at: 18; cx: 96; cy: 52; seed: 11; count: 12; reach: 30 }
            Burst { at: 24; cx: 380; cy: 40; seed: 23; count: 12; reach: 34 }
            Burst { at: 31; cx: 250; cy: 30; seed: 37; count: 14; reach: 38 }
            Burst { at: 36; cx: 150; cy: 64; seed: 51; count: 10; reach: 26 }

            Band {
                x: -ci.ox + ci.px(-480 * (1 - ci.out3(ci.seg(0, 4))))
                y: ci.px(100)
            }
            Slam {
                text: "STAGE CLEAR"
                // after the last letter lands they blink bone and gold, arcade style
                tone: ci.fr > stage.lastLand && ci.fr < stage.lastLand + 8 && Math.floor(ci.fr / 2) % 2 ? 0 : 2
                at: 6; gap: 2; travel: 4; from: Qt.point(0, -110)
                x: ci.px(240 - 137); y: ci.px(106)
            }
            Repeater {
                model: 11
                delegate: Burst {
                    required property int index
                    at: 6 + index * 2; cx: 240 - 137 + index * 25 + 12; cy: 140
                    seed: index * 7 + 2; count: 4; reach: 10
                }
            }
            Mid {
                x: ci.px(240 - 137); y: ci.px(148)
                visible: ci.fr >= 30
                text: "SCORE " + String(Math.round(Number(Qt.formatDateTime(ci.now, "hhmm")) * 100 * ci.seg(30, 42))).padStart(6, "0")
            }
            Mid {
                x: ci.px(240 + 137 - 42); y: ci.px(148)
                visible: ci.fr >= 36 && Math.floor(ci.fr / 3) % 2 === 0
                row: 2
                text: "+1 SOUL"
            }
            // he runs in along the band and hops on the landings
            Sprite {
                mood: "excited"
                x: ci.px(-80 + 110 * ci.out3(ci.seg(4, 22)))
                y: ci.px(100 - 56 - 14 * Math.abs(Math.sin(ci.fr / 5 * Math.PI)))
            }
        }
    }

    // =====================================================================
    // banner
    // =====================================================================
    Item {
        id: banner
        visible: ci.scene === "banner"
        anchors.fill: parent
        // the world dims, a pixel at a time, to about half
        Rectangle {
            anchors.fill: parent
            color: "#0b0a0d"
            layer.enabled: banner.visible
            layer.effect: DitherEffect { progress: 0.5 * ci.seg(0, 14); cell: ci.k; axis: Qt.point(0, 0) }
        }
        Item {
            id: bannerArt
            anchors.fill: parent
            readonly property real shown: ci.seg(4, 18)
            layer.enabled: banner.visible && shown < 1
            layer.effect: DitherEffect { progress: bannerArt.shown; cell: ci.k; axis: Qt.point(0, 0) }
            Band { x: 0; y: ci.oy + ci.px(107) }
            Slam {
                text: "YOU LIVED"; tone: 2
                at: 4; gap: 0; travel: 0
                spacing: Math.round(5 * ci.seg(4, 50))
                x: Math.round((ci.width - width) / 2 / ci.k) * ci.k
                y: ci.oy + ci.px(117)
            }
        }
        // embers drifting up past it
        Repeater {
            model: 18
            delegate: Rectangle {
                required property int index
                readonly property real sx: ci.hash(index + 1) * 480
                readonly property real rise: (ci.fr + ci.hash(index * 5 + 2) * 60) * (0.9 + ci.hash(index * 3) * 0.8)
                width: ci.k * (index % 3 === 0 ? 2 : 1); height: ci.k
                color: Math.floor((ci.fr + index) / 3) % 3 === 0 ? "#f6b46a" : "#e8803f"
                x: ci.ox + ci.px(sx + 6 * Math.sin((ci.fr + index * 7) / 8))
                y: ci.oy + ci.px(270 - (rise * 3.2) % 270)
                visible: ci.fr > 6 && Math.floor((ci.fr + index * 2) / 5) % 4 !== 0
            }
        }
    }

    // =====================================================================
    // fight
    // =====================================================================
    Item {
        id: fight
        visible: ci.scene === "fight"
        anchors.fill: parent
        readonly property int sh: ci.shakeFrom([12, 33, 39, 50])
        readonly property bool vs: ci.fr < 24
        readonly property real lockHp: 1 - ci.out3(ci.seg(39, 46))
        readonly property real lockLag: 1 - ci.seg(42, 50)
        Rectangle { anchors.fill: parent; color: "#0b0a0d" }
        Item {
            x: ci.ox + ci.px(fight.sh); y: ci.oy
            width: 480 * ci.k; height: 270 * ci.k

            // -- the VS screen --
            Item {
                anchors.fill: parent
                visible: fight.vs
                Image { anchors.fill: parent; source: ci.dir + "vs.png"; smooth: false }
                Image {
                    width: 148 * ci.k; height: 128 * ci.k
                    mirror: true
                    x: ci.px(20 - 200 * (1 - ci.out3(ci.seg(1, 7))))
                    y: ci.px(270 - 128 - 24)
                    source: ci.dir + "portrait.png"; smooth: false
                }
                Cel {
                    source: ci.dir + "padlock-big.png"; cw: 128; ch: 144
                    x: ci.px(480 - 128 - 34 + 220 * (1 - ci.out3(ci.seg(5, 11))))
                    y: ci.px(270 - 144 - 30)
                }
                Big { text: "REAPER"; row: 0; x: ci.px(24); y: ci.px(270 - 22); visible: ci.fr >= 8 }
                Big { text: "THE LOCK"; row: 0; x: ci.px(480 - 24 - 8 * 13); y: ci.px(270 - 22); visible: ci.fr >= 11 }
                Slam {
                    text: "VS"; tone: 1; flashTone: 0
                    at: 12; gap: 1; travel: 2; from: Qt.point(0, -80)
                    x: ci.px(240 - 26); y: ci.px(60)
                }
                Burst { at: 12; cx: 240; cy: 96; seed: 3; count: 10; reach: 34 }
            }
            Rectangle { anchors.fill: parent; color: "#ebcfb1"; visible: ci.fr === 24 }

            // -- the fight --
            Item {
                anchors.fill: parent
                visible: !fight.vs
                Image {
                    x: 0; y: ci.px(150); width: 480 * ci.k; height: 40 * ci.k
                    source: ci.dir + "speed.png"; smooth: false; opacity: 0.6
                }
                // health bars
                Repeater {
                    model: 2
                    delegate: Item {
                        id: bar
                        required property int index
                        readonly property bool far: index === 1
                        x: ci.px(far ? 480 - 20 - 180 : 20); y: ci.px(18)
                        width: 180 * ci.k; height: 12 * ci.k
                        PixelFrame { k: ci.k; steps: [1]; fill: "#131217"; edge: "#5d534f"; lip: "transparent" }
                        Rectangle {   // the red that lags behind a hit
                            readonly property real v: bar.far ? fight.lockLag : 1
                            x: bar.far ? bar.width - width - 2 * ci.k : 2 * ci.k; y: 2 * ci.k
                            width: ci.px(176 * v); height: 8 * ci.k; color: "#8f3c29"
                        }
                        Rectangle {
                            readonly property real v: bar.far ? fight.lockHp : 1
                            x: bar.far ? bar.width - width - 2 * ci.k : 2 * ci.k; y: 2 * ci.k
                            width: ci.px(176 * v); height: 8 * ci.k
                            color: "#dcb57e"
                            Rectangle { width: parent.width; height: ci.k; color: "#f7e6cc" }
                        }
                        Mid {
                            text: bar.far ? "THE LOCK" : "REAPER"
                            x: bar.far ? bar.width - width : 0; y: 14 * ci.k
                        }
                    }
                }
                Big { text: "99"; row: 0; x: ci.px(240 - 13); y: ci.px(14) }
                // the reaper squares up, dashes in and cuts
                Sprite {
                    mood: ci.fr >= 36 ? "excited" : "alert"
                    x: ci.px(70 + 200 * ci.out3(ci.seg(35, 38)) - 150 * ci.seg(44, 48))
                    y: ci.px(196)
                }
                Cel {
                    source: ci.dir + "padlock.png"; cw: 64; ch: 72
                    cel: ci.fr >= 44 ? 2 : (ci.fr >= 39 && ci.fr < 44 && ci.fr % 2 === 0) ? 1 : 0
                    x: ci.px(330 + (ci.fr >= 39 && ci.fr < 44 ? (ci.fr % 2 ? 3 : -3) : 0))
                    y: ci.px(184 + (ci.fr >= 52 ? (ci.fr - 52) * 6 : 0))
                }
                Cel {
                    source: ci.dir + "streak.png"; cw: 64; ch: 48
                    cel: Math.max(0, Math.min(2, ci.fr - 38))
                    visible: ci.fr >= 38 && ci.fr < 41
                    x: ci.px(322); y: ci.px(196)
                }
                Burst { at: 39; cx: 362; cy: 220; seed: 17; count: 10; reach: 30 }
                Slam {
                    text: "READY?"; tone: 0
                    at: 25; gap: 0; travel: 3; from: Qt.point(300, 0)
                    x: ci.px(240 - 75); y: ci.px(90)
                    visible: ci.fr < 31
                }
                Slam {
                    text: "GO!"; tone: 1; flashTone: 0
                    at: 31; gap: 1; travel: 1; from: Qt.point(0, -30)
                    x: ci.px(240 - 38); y: ci.px(90)
                    visible: ci.fr >= 30 && ci.fr < 36
                }
                Slam {
                    text: "K.O."; tone: 1; flashTone: 0
                    at: 50; gap: 2; travel: 2; from: Qt.point(0, -60)
                    x: ci.px(240 - 50); y: ci.px(86)
                }
                Burst { at: 50; cx: 240; cy: 104; seed: 29; count: 14; reach: 46 }
            }
            Rectangle { anchors.fill: parent; color: "#c7582e"; visible: ci.fr === 39 || ci.fr === 50 }
        }
    }

    // =====================================================================
    // battle
    // =====================================================================
    Item {
        id: battle
        visible: ci.scene === "battle"
        anchors.fill: parent
        readonly property var lines: ["A WILD LOCK APPEARED!", "REAPER USED SLASH!", "IT'S SUPER EFFECTIVE!",
                                      ci.phase === "day" ? "THE DAY IS YOURS." : ci.phase === "dawn" ? "A NEW DAY BEGINS."
                                      : ci.phase === "dusk" ? "THE EVENING IS YOURS." : "THE NIGHT IS YOURS."]
        readonly property var starts: [10, 24, 40, 52]
        readonly property int line: {
            let l = -1
            for (let i = 0; i < starts.length; i++) if (ci.fr >= starts[i]) l = i
            return l
        }
        readonly property real hp: 1 - ci.seg(36, 44)
        readonly property int sh: ci.shakeFrom([35])

        // the battle swipe: strips close in from alternate sides
        Repeater {
            model: 12
            delegate: Rectangle {
                required property int index
                readonly property real w: ci.seg(index % 3, 6 + index % 3)
                color: "#0b0a0d"
                y: Math.floor(index * ci.height / 12)
                height: Math.ceil(ci.height / 12) + 1
                width: Math.ceil(ci.width * w / ci.k) * ci.k
                x: index % 2 ? ci.width - width : 0
            }
        }
        Item {
            x: ci.ox + ci.px(battle.sh); y: ci.oy
            width: 480 * ci.k; height: 270 * ci.k
            visible: ci.fr >= 8
            Image {
                x: 0; y: ci.px(150); width: 480 * ci.k; height: 40 * ci.k
                source: ci.dir + "speed.png"; smooth: false; opacity: 0.25
            }
            Image { source: ci.dir + "platform.png"; smooth: false; width: 112 * ci.k; height: 22 * ci.k; x: ci.px(300); y: ci.px(112) }
            Image { source: ci.dir + "platform.png"; smooth: false; width: 112 * ci.k; height: 22 * ci.k; x: ci.px(64); y: ci.px(196) }
            // the lock slides in from the left as the reaper does from the right
            Item {
                x: ci.px(324 - 300 * (1 - ci.out3(ci.seg(8, 14))))
                y: ci.px(54)
                width: 64 * ci.k; height: 72 * ci.k
                clip: true
                Cel {
                    source: ci.dir + "padlock.png"; cw: 64; ch: 72
                    cel: ci.fr >= 46 ? 2 : 0
                    visible: !(ci.fr >= 35 && ci.fr < 43 && ci.fr % 2)
                    y: ci.px(ci.fr >= 48 ? (ci.fr - 48) * 5 : 0)
                }
            }
            Cel {
                source: ci.dir + "streak.png"; cw: 64; ch: 48
                cel: Math.max(0, Math.min(2, ci.fr - 34))
                visible: ci.fr >= 34 && ci.fr < 37
                x: ci.px(322); y: ci.px(66)
            }
            Burst { at: 35; cx: 356; cy: 92; seed: 41; count: 9; reach: 26 }
            Sprite {
                mood: ci.fr >= 30 && ci.fr < 40 ? "excited" : "alert"
                x: ci.px(84 + 300 * (1 - ci.out3(ci.seg(8, 14))))
                y: ci.px(146)
            }
            // the lock's name card and health
            Item {
                x: ci.px(40); y: ci.px(40)
                width: 150 * ci.k; height: 30 * ci.k
                visible: ci.fr >= 14
                PixelFrame { k: ci.k; steps: [2, 1] }
                Mid { text: "LOCK"; x: ci.px(8); y: ci.px(5) }
                Mid { text: "LV99"; row: 3; x: ci.px(150 - 8 - 24); y: ci.px(5) }
                Mid { text: "HP"; row: 2; x: ci.px(8); y: ci.px(17) }
                Rectangle {
                    x: ci.px(22); y: ci.px(18); width: 118 * ci.k; height: 5 * ci.k; color: "#24262d"
                    Rectangle {
                        width: ci.px(118 * battle.hp); height: parent.height
                        color: battle.hp > 0.5 ? "#bd8e59" : battle.hp > 0.2 ? "#e8803f" : "#c7582e"
                    }
                }
            }
            // the text box
            Item {
                x: ci.px(24); y: ci.px(212)
                width: 432 * ci.k; height: 46 * ci.k
                PixelFrame { k: ci.k }
                Mid {
                    readonly property int i: battle.line
                    readonly property string full: i >= 0 ? battle.lines[i] : ""
                    x: ci.px(14); y: ci.px(12)
                    text: full.slice(0, i >= 0 ? Math.min(full.length, (ci.fr - battle.starts[i]) * 3) : 0)
                    row: i === 3 ? 3 : 0
                }
                Image {
                    x: ci.px(432 - 18); y: ci.px(32 + (Math.floor(ci.fr / 4) % 2))
                    width: 7 * ci.k; height: 5 * ci.k
                    source: ci.dir + "arrow.png"; smooth: false
                    visible: battle.line >= 0
                }
            }
        }
    }
}
