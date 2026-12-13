// Reaper OS: the graveyard, stacked from pixel-art layers (art/graveyard.py).
// Each layer is drawn at a whole-number scale with no smoothing, and slides by
// whole art pixels with `parallax` (-1..1): near layers move more than far
// ones. One 12 fps clock drives everything; when `running` is false the scene
// holds still and the compositor has nothing to redraw. Clouds and a low,
// torn scud drift across the moon, the grass sways, candles flicker on the
// graves, firelight moves in the ruins and embers rise. As the reaper gets to
// know you, keepsakes gather on the hill: `candles` lit for hourglasses that
// ran out and `flowers` on the graves, placed in an order of `keepsakeSeed`.
//
// Plain QtQuick, so it can be previewed outside Quickshell.
import QtQuick
import "bond.js" as B

Item {
    id: scene

    property string dir: "/usr/share/reaper-os/scene"
    property string companionDir: "/usr/share/reaper-os/companion"
    property var meta: null          // scene.json
    property var sprites: null       // companion/reaper.json
    property real parallax: 0
    property bool running: true
    property string mood: "idle"
    property int tick: 0             // 12 per second
    property bool ownClock: true     // false when a parent drives `tick`
    property int candles: 0
    property int flowers: 0
    property int keepsakeSeed: 0
    property bool lantern: false     // up past your usual hour: he keeps watch with you
    property bool snow: false        // winter (Reaper.season)
    // The season the graveyard is in: autumn as it was drawn, or winter (bare
    // tree, frost-bitten grass), spring (blossom, new grass, petals falling) or
    // summer (green). Each season swaps in its own tree, grass and falling
    // leaves from meta.seasons; everything else is shared.
    property string season: "autumn"
    readonly property var m: seasoned(meta, season)
    function seasoned(base, s) {
        if (!base || !base.seasons || !base.seasons[s]) return base
        const sp = base.seasons[s]
        const o = Object.assign({}, base)
        o.layers = base.layers.map(l => sp.layers[l.name] ? Object.assign({}, l, sp.layers[l.name]) : l)
        o.leaves = sp.leaves
        o.leaf = sp.leaf || ""
        return o
    }
    readonly property var keeps: meta && meta.keepsakes ? meta.keepsakes : null
    function pick(slots, n) {
        const out = []
        for (let i = 0; i < Math.min(n, slots.length); i++) {
            const at = B.slot(i, slots.length, keepsakeSeed)
            out.push({ x: slots[at].x, y: slots[at].y, look: (at + keepsakeSeed) % 997 })
        }
        return out
    }
    readonly property var litCandles: keeps ? pick(keeps.candles, candles) : []
    readonly property var grownFlowers: keeps ? pick(keeps.flowers, flowers) : []

    readonly property int artW: meta ? meta.width : 512
    readonly property int artH: meta ? meta.height : 270
    readonly property int visibleW: meta ? meta.visible : 480
    readonly property int fps: meta ? meta.fps : 12
    readonly property real seconds: tick / fps
    // The whole-number scale that covers the screen; the art is centred and cropped.
    readonly property int k: Math.max(1, Math.ceil(Math.max(width / visibleW, height / artH)))
    readonly property int ox: Math.round((width - artW * k) / 2)
    readonly property int oy: Math.round((height - artH * k) / 2)

    function shiftFor(depth) {
        return -Math.round(parallax * depth / 2) * k
    }
    function url(name) {
        return "file://" + dir + "/" + name + ".png"
    }

    clip: true

    Timer {
        interval: Math.round(1000 / scene.fps)
        repeat: true
        running: scene.ownClock && scene.running && scene.visible && scene.m !== null
        onTriggered: scene.tick = (scene.tick + 1) % (scene.fps * 3600)
    }

    Item {
        id: art
        x: scene.ox
        y: scene.oy
        width: scene.artW * scene.k
        height: scene.artH * scene.k

        Repeater {
            model: scene.m ? scene.m.layers : []
            delegate: Item {
                id: layer
                required property var modelData
                required property int index
                readonly property var spec: modelData
                readonly property int frames: spec.frames || 1
                readonly property int frame: frames > 1 ? Math.floor(scene.seconds * spec.fps) % frames : 0
                // Scrolling strips step a whole art pixel at a time.
                readonly property int drift: spec.scroll ? ((Math.floor(scene.seconds * spec.scroll) % spec.w) + spec.w) % spec.w : 0
                x: scene.shiftFor(spec.depth)
                y: spec.y * scene.k
                z: index * 10
                width: scene.artW * scene.k
                height: spec.h * scene.k
                clip: frames > 1 || spec.scroll !== 0

                Image {
                    source: scene.url(layer.spec.file || layer.spec.name)
                    smooth: false
                    mipmap: false
                    cache: true
                    width: sourceSize.width * scene.k
                    height: sourceSize.height * scene.k
                    x: layer.frames > 1 ? -layer.frame * layer.spec.w * scene.k : -layer.drift * scene.k
                }
                Image {
                    // The second copy of a scrolling strip, so it wraps.
                    visible: layer.spec.scroll !== 0
                    source: visible ? scene.url(layer.spec.file || layer.spec.name) : ""
                    smooth: false
                    width: sourceSize.width * scene.k
                    height: sourceSize.height * scene.k
                    x: (layer.spec.w - layer.drift) * scene.k
                }
            }
        }

        // Four-point stars that twinkle in turn, behind the clouds.
        Repeater {
            model: scene.m ? scene.m.sparkles : []
            delegate: Item {
                required property var modelData
                readonly property int step: Math.floor((scene.seconds / 8 + modelData.phase) * 10) % 10
                x: (modelData.x - 3) * scene.k + scene.shiftFor(1)
                y: (modelData.y - 3) * scene.k
                z: 15
                width: 7 * scene.k
                height: 7 * scene.k
                clip: true
                Image {
                    source: scene.url("sparkle")
                    smooth: false
                    width: sourceSize.width * scene.k
                    height: sourceSize.height * scene.k
                    x: -(parent.step < 5 ? parent.step : 0) * 7 * scene.k
                }
            }
        }

        // The reaper in the grass, between the slope and the near grass.
        Item {
            id: reaper
            readonly property var place: scene.m ? scene.m.reaper : null
            readonly property var anim: scene.sprites && scene.sprites.moods ? scene.sprites.moods[scene.mood] : null
            readonly property int cw: scene.sprites ? scene.sprites.cell[0] : 72
            readonly property int ch: scene.sprites ? scene.sprites.cell[1] : 60
            readonly property int frame: anim ? Math.floor(scene.seconds * anim.fps) % anim.frames : 0
            visible: place !== null && anim !== null
            x: (place ? place.x : 0) * scene.k + scene.shiftFor(place ? place.depth : 0)
            y: (place ? place.y : 0) * scene.k
            // Just above the ground layer, below the tree and the near grass.
            z: scene.m ? scene.m.layers.findIndex(l => l.name === scene.m.reaper_after) * 10 + 5 : 0
            width: cw * scene.k
            height: ch * scene.k
            clip: true
            Image {
                source: "file://" + scene.companionDir + "/reaper-" + scene.mood + ".png"
                smooth: false
                width: sourceSize.width * scene.k
                height: sourceSize.height * scene.k
                x: -reaper.frame * reaper.cw * scene.k
            }
        }

        // Crows crossing the sky by day: flap, glide, flap.
        Repeater {
            model: scene.m && scene.m.birds ? scene.m.birds : []
            delegate: Item {
                id: bird
                required property var modelData
                readonly property var spec: scene.m.bird
                readonly property real loop: scene.m.loop / scene.fps
                readonly property real t: (scene.seconds / loop + modelData.phase) % 1
                readonly property real ax: modelData.x0 + modelData.dx * t
                readonly property real px: modelData.left ? scene.artW - ax : ax
                readonly property bool gliding: ((scene.seconds / 2 + modelData.phase) % 1) < modelData.glide
                readonly property int beat: gliding ? 1 : Math.floor(scene.seconds * modelData.flap) % spec.frames
                visible: px > -spec.w && px < scene.artW
                x: Math.round(px) * scene.k + scene.shiftFor(spec.depth)
                y: Math.round(modelData.y0 + modelData.dy * t + modelData.bob * Math.sin(2 * Math.PI * t * 5)) * scene.k
                z: scene.m.layers.findIndex(l => l.name === spec.after) * 10 + 5
                width: spec.w * scene.k
                height: spec.h * scene.k
                clip: true
                Image {
                    source: scene.url("bird")
                    smooth: false
                    mirror: bird.modelData.left
                    width: sourceSize.width * scene.k
                    height: sourceSize.height * scene.k
                    x: -(bird.modelData.left ? bird.spec.frames - 1 - bird.beat : bird.beat) * bird.spec.w * scene.k
                }
            }
        }

        // Fire: candles on the graves and firelight deep in the ruins. Each
        // flame steps through its kind's flicker sequence, out of step with
        // the others by its phase.
        Repeater {
            model: scene.m && scene.m.flames ? scene.m.flames : []
            delegate: Item {
                id: flame
                required property var modelData
                readonly property var kind: scene.m.fire[modelData.kind]
                readonly property int look: kind.seq[(scene.tick + modelData.phase) % kind.seq.length]
                x: modelData.x * scene.k + scene.shiftFor(modelData.depth)
                y: modelData.y * scene.k
                z: scene.m.layers.findIndex(l => l.name === modelData.after) * 10 + 6
                width: kind.w * scene.k
                height: kind.h * scene.k
                clip: true
                Image {
                    source: scene.url("fire-" + flame.modelData.kind)
                    smooth: false
                    width: sourceSize.width * scene.k
                    height: sourceSize.height * scene.k
                    x: -flame.look * flame.kind.w * scene.k
                }
            }
        }
        // His lantern, set down by his feet.
        Item {
            id: lamp
            readonly property var spec: scene.m && scene.m.lantern ? scene.m.lantern : null
            readonly property int look: spec ? spec.seq[scene.tick % spec.seq.length] : 0
            visible: spec !== null && scene.lantern
            x: (spec ? spec.x : 0) * scene.k + scene.shiftFor(spec ? spec.depth : 0)
            y: (spec ? spec.y : 0) * scene.k
            z: spec ? scene.m.layers.findIndex(l => l.name === spec.after) * 10 + 6 : 0
            width: (spec ? spec.w : 0) * scene.k
            height: (spec ? spec.h : 0) * scene.k
            clip: true
            Image {
                source: lamp.visible ? scene.url("lantern") : ""
                smooth: false
                width: sourceSize.width * scene.k
                height: sourceSize.height * scene.k
                x: -lamp.look * (lamp.spec ? lamp.spec.w : 0) * scene.k
            }
        }
        // Keepsakes: flowers on the graves, and candles that each burn to their
        // own flicker.
        Repeater {
            model: scene.grownFlowers
            delegate: Item {
                id: bloom
                required property var modelData
                readonly property var spec: scene.keeps.flower
                x: modelData.x * scene.k + scene.shiftFor(scene.keeps.depth)
                y: modelData.y * scene.k
                z: scene.m.layers.findIndex(l => l.name === scene.keeps.after) * 10 + 6
                width: spec.w * scene.k
                height: spec.h * scene.k
                clip: true
                Image {
                    source: scene.url("keepsake-flower")
                    smooth: false
                    width: sourceSize.width * scene.k
                    height: sourceSize.height * scene.k
                    x: -(bloom.modelData.look % bloom.spec.kinds) * bloom.spec.w * scene.k
                }
            }
        }
        Repeater {
            model: scene.litCandles
            delegate: Item {
                id: lit
                required property var modelData
                readonly property var kind: scene.m.fire.candle
                readonly property int look: kind.seq[(scene.tick + modelData.look) % kind.seq.length]
                x: modelData.x * scene.k + scene.shiftFor(scene.keeps.depth)
                y: modelData.y * scene.k
                z: scene.m.layers.findIndex(l => l.name === scene.keeps.after) * 10 + 6
                width: kind.w * scene.k
                height: kind.h * scene.k
                clip: true
                Image {
                    source: scene.url("fire-candle")
                    smooth: false
                    width: sourceSize.width * scene.k
                    height: sourceSize.height * scene.k
                    x: -lit.look * lit.kind.w * scene.k
                }
            }
        }
        // Embers lifting off the candles, cooling from gold to rust as they rise.
        Repeater {
            model: scene.m && scene.m.embers ? scene.m.embers : []
            delegate: Rectangle {
                required property var modelData
                readonly property real loop: scene.m.loop / scene.fps
                readonly property real t: ((scene.seconds / loop) * modelData.cycles + modelData.phase) % 1
                readonly property real u: t / 0.7
                visible: t < 0.7
                x: Math.round(modelData.x0 + modelData.sway * Math.sin(2 * Math.PI * (u * 1.5 + modelData.phase))) * scene.k
                   + scene.shiftFor(modelData.depth)
                y: Math.round(modelData.y0 - modelData.rise * u) * scene.k
                z: scene.m.layers.findIndex(l => l.name === modelData.after) * 10 + 7
                width: scene.k
                height: scene.k
                color: scene.m.ember_colors[u < 0.35 ? 0 : u < 0.7 ? 1 : 2]
            }
        }

        // Snow, drifting down in three depths; nothing at all outside winter.
        Repeater {
            model: scene.snow && scene.m && scene.m.snow ? scene.m.snow : []
            delegate: Rectangle {
                required property var modelData
                readonly property real loop: scene.m.loop / scene.fps
                readonly property real t: ((scene.seconds / loop) * modelData.cycles + modelData.phase) % 1
                x: Math.round(modelData.x0 + modelData.drift * t + modelData.sway * Math.sin(2 * Math.PI * (t * 4 + modelData.phase))) * scene.k
                   + scene.shiftFor(modelData.depth)
                y: Math.round(-4 + (scene.artH + 8) * t) * scene.k
                z: modelData.after === "front" ? 1001 : scene.m.layers.findIndex(l => l.name === modelData.after) * 10 + 8
                width: modelData.size * scene.k
                height: modelData.size * scene.k
                color: scene.m.snow_colors[modelData.col]
            }
        }
        // Leaves blowing off the tree, turning as they fall.
        Repeater {
            model: scene.m ? scene.m.leaves : []
            delegate: Item {
                id: leaf
                required property var modelData
                readonly property real loop: scene.m.loop / scene.fps
                readonly property real t: ((scene.seconds / loop) * modelData.cycles + modelData.phase) % 1
                readonly property int turn: Math.floor(t * modelData.spin * 16) % 4
                visible: t < 0.97
                x: Math.round(modelData.x0 + modelData.drift * t + modelData.sway * Math.sin(2 * Math.PI * t * 3)) * scene.k
                   + scene.shiftFor(scene.m.leaves_depth)
                y: Math.round(modelData.y0 + modelData.fall * t + 4 * Math.sin(2 * Math.PI * t * 2)) * scene.k
                z: 1000
                width: 4 * scene.k
                height: 3 * scene.k
                clip: true
                Image {
                    source: scene.url(scene.m.leaf || "leaf")
                    smooth: false
                    width: sourceSize.width * scene.k
                    height: sourceSize.height * scene.k
                    x: -leaf.turn * 4 * scene.k
                }
            }
        }
    }
}
