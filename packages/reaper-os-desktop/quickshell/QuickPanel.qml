// Quick settings, the panel's face: stone tiles (Wi-Fi, Bluetooth, day or
// night, quiet, sounds, graveyard air, night light, keep awake, power, the
// microphone, and airplane mode, a VPN, the hotspot and the rotation lock where there are any),
// ember sliders for sound and brightness, and the music that's playing. Pure QtQuick, fed by QuickSettings.qml, so it can be
// previewed without Quickshell. Two screen pixels to the art pixel.
//
// Tap a tile to switch it; right-click Wi-Fi or Bluetooth for the full
// settings. Click or drag a slider, or scroll over it. It drops a few art
// pixels and dithers in from the bar (reveal); tiles light with a short
// ember sweep when they turn on.
import QtQuick

Item {
    id: q
    // Fonts and text size from Look.qml, through the window that holds
    // this; plain monospace when it is shown on its own.
    property string fontFamily: "monospace"
    property real fontScale: 1
    property string titleFamily: fontFamily
    property real titleScale: fontScale
    // Pixel fonts have no bold, and a made-up one smears them.
    property bool fontBold: true
    property string barDir: "/usr/share/reaper-os/bar"
    property real reveal: 1
    property bool animate: true

    property bool wifiOn: true
    property string wifiName: ""
    property bool btOn: false
    property string btName: ""
    property int btBattery: -1              // the connected device's battery, when it tells
    property bool btPresent: true
    property bool wifiPresent: true
    property string modeSetting: "auto"     // auto | day | night
    property bool day: false
    property bool quiet: false
    property int held: 0
    property string quietUntil: ""          // "14:30" when quiet was turned on for a while
    property bool sounds: false             // the small UI sounds
    property bool ambience: false           // wind and candles, or the day breeze
    property string nightLight: "off"       // off | night | on
    property bool nightLightActive: false   // warming the screen right now
    property bool awake: false              // keep awake
    property string power: ""               // saver | balanced | performance; "" without power-profiles-daemon
    property bool hasMic: false
    property bool micMuted: false
    property var vpns: []                   // the VPNs you've added, by name
    property var vpnOn: []                  // the ones switched on
    property bool hotspotCan: false         // a Wi-Fi adapter to share from
    property bool hotspotOn: false
    property string hotspotName: ""
    property bool airplaneCan: false        // rfkill knows a radio
    property bool airplaneOn: false
    property bool rotateCan: false          // a 2-in-1's accelerometer turns the screen
    property bool rotateLocked: false
    property bool oskCan: false             // a touchscreen: keys on the screen
    property bool oskOn: false
    property real volume: 0.5
    property bool muted: false
    property real brightness: -1            // 0..1, -1 without a backlight
    property real battery: -1
    property bool charging: false
    // The music: hasPlayer, title, artist, playing, progress (0..1, -1 unknown)
    property bool hasPlayer: false
    property string title: ""
    property string artist: ""
    property bool playing: false
    property real progress: -1
    property bool canPrev: true
    property bool canNext: true

    signal wifiToggled()
    signal wifiMore()
    signal btToggled()
    signal btMore()
    signal modeClicked()
    signal quietToggled()
    signal soundsToggled()
    signal ambienceToggled()
    signal nightLightClicked()
    signal awakeToggled()
    signal powerClicked()
    signal micToggled()
    signal vpnToggled()
    signal vpnMore()
    signal hotspotToggled()
    signal airplaneToggled()
    signal rotateToggled()
    signal oskToggled()
    signal volumeSet(real v)
    signal muteToggled()
    signal soundMore()
    signal brightnessSet(real v)
    signal previous()
    signal playPause()
    signal next()
    signal closeRequested()

    // Screen pixels per art pixel: 2, or with fractional scaling the nearest
    // whole number of real pixels (3 at 125%), so every pixel stays even.
    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    readonly property int pad: 6
    readonly property int artW: 152
    readonly property int tileW: (artW - 2 * pad - 4) / 2
    readonly property int tileH: 22
    // Ten tiles, and more for airplane mode, a VPN, the hotspot and the
    // rotation lock when there are any.
    readonly property int tiles: 10 + (airplaneCan ? 1 : 0) + (vpns.length > 0 ? 1 : 0) + (hotspotCan ? 1 : 0) + (rotateCan ? 1 : 0) + (oskCan ? 1 : 0)
    readonly property int tileRows: Math.ceil(tiles / 2)
    readonly property int tilesH: tileH * tileRows + 4 * (tileRows - 1)
    readonly property int headH: 12
    readonly property int sliderH: 13
    readonly property int mediaH: hasPlayer ? 27 : 0
    readonly property int artH: pad + headH + 3 + tilesH + 5 + sliderH * (brightness >= 0 ? 2 : 1) + (hasPlayer ? 4 + mediaH : 0) + pad

    width: artW * k
    height: artH * k
    // It grows and shrinks a row at a time when the music comes or goes.
    Behavior on height { enabled: q.animate; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    clip: true

    transform: Translate { y: -Math.round((1 - q.reveal) * 6) * q.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: q.reveal; cell: q.k; axis: Qt.point(0.3, 0.6) }

    readonly property color ink: "#131217"
    readonly property color edge: "#5d534f"
    readonly property color text1: "#ebcfb1"
    readonly property color text2: "#87776d"

    // The frame: ink with a stone edge, stepped corners and a lighter lip on top.
    PixelFrame { k: q.k; fill: q.ink; edge: q.edge }

    // Clicks inside the panel stay inside it.
    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds }

    focus: true
    Keys.onEscapePressed: q.closeRequested()

    // -- header: a name and the battery --
    Text {
        x: q.pad * q.k; y: q.pad * q.k
        height: q.headH * q.k
        verticalAlignment: Text.AlignVCenter
        text: "vigil"
        color: q.text2
        font.family: q.fontFamily; font.pixelSize: Math.round(12 * q.fontScale); font.bold: q.fontBold; font.letterSpacing: 2
        renderType: Text.NativeRendering
    }
    Text {
        anchors.right: parent.right; anchors.rightMargin: q.pad * q.k
        y: q.pad * q.k
        height: q.headH * q.k
        verticalAlignment: Text.AlignVCenter
        visible: q.battery >= 0
        text: Math.round(q.battery) + "%" + (q.charging ? "  charging" : "")
        color: q.battery < 20 && !q.charging ? "#c7582e" : q.text2
        font.family: q.fontFamily; font.pixelSize: Math.round(11 * q.fontScale)
        renderType: Text.NativeRendering
    }
    Rectangle { x: q.pad * q.k; y: (q.pad + q.headH + 1) * q.k; width: (q.artW - 2 * q.pad) * q.k; height: q.k; color: "#1b1b21" }

    // -- the tiles --
    component Tile: Item {
        id: tile
        property string glyph: ""
        property int glyphW: 7
        property int glyphH: 7
        property string label: ""
        property string sub: ""
        property bool on: false
        property bool pressed: tap.pressed
        signal clicked()
        signal more()
        width: q.tileW * q.k
        height: q.tileH * q.k
        // The ember sweep: when a tile turns on, its lit floor runs left to right.
        property real lit: on ? 1 : 0
        Behavior on lit { enabled: q.animate; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        transform: Translate { y: tile.pressed ? q.k : 0 }

        // The body with stepped corners; its lip is light on top when on, a
        // stone edge when off.
        PixelFrame {
            k: q.k; steps: [2, 1]
            fill: tile.on ? "#3b2f22" : "#1b1b21"; edge: fill
            lip: tile.on ? "#8a6c45" : (hover.hovered ? "#5d534f" : "#24262d"); lipRow: 0
        }
        Rectangle {   // the ember floor
            x: 2 * q.k; y: parent.height - q.k
            width: Math.round((parent.width - 4 * q.k) * tile.lit / q.k) * q.k
            height: q.k
            color: "#e8803f"
        }
        Image {
            x: (4 + (7 - Math.min(7, tile.glyphW)) / 2) * q.k
            y: Math.round((q.tileH - tile.glyphH) / 2) * q.k
            source: tile.glyph.length ? "file://" + q.barDir + "/" + tile.glyph + ".png" : ""
            smooth: false
            width: tile.glyphW * q.k; height: tile.glyphH * q.k
            opacity: tile.on ? 1 : 0.5
        }
        Text {
            x: 15 * q.k; y: 3 * q.k
            width: parent.width - 18 * q.k
            text: tile.label
            elide: Text.ElideRight
            color: tile.on ? q.text1 : "#ab9a8c"
            font.family: q.fontFamily; font.pixelSize: Math.round(12 * q.fontScale); font.bold: q.fontBold
            renderType: Text.NativeRendering
        }
        Text {
            x: 15 * q.k; y: 12 * q.k
            width: parent.width - 18 * q.k
            text: tile.sub
            elide: Text.ElideRight
            color: tile.on ? "#bd8e59" : "#5d534f"
            font.family: q.fontFamily; font.pixelSize: Math.round(11 * q.fontScale)
            renderType: Text.NativeRendering
        }
        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
        TapHandler { id: tap; acceptedButtons: Qt.LeftButton; onTapped: tile.clicked() }
        TapHandler { acceptedButtons: Qt.RightButton; onTapped: tile.more() }
    }

    Grid {
        x: q.pad * q.k
        y: (q.pad + q.headH + 3) * q.k
        columns: 2
        spacing: 4 * q.k
        Tile {
            glyph: "wifi"; glyphW: 9; glyphH: 7
            label: "Wi-Fi"
            on: q.wifiOn
            sub: !q.wifiPresent ? "none" : !q.wifiOn ? "off" : q.wifiName.length ? q.wifiName : "not joined"
            onClicked: q.wifiToggled()
            onMore: q.wifiMore()
        }
        Tile {
            glyph: "bluetooth"; glyphW: 7; glyphH: 9
            label: "Bluetooth"
            on: q.btOn
            sub: !q.btPresent ? "none" : !q.btOn ? "off" : q.btName.length ? (q.btBattery >= 0 ? q.btBattery + "% · " : "") + q.btName : "on"
            onClicked: q.btToggled()
            onMore: q.btMore()
        }
        Tile {
            glyph: q.day ? "sun" : "moon"
            label: q.day ? "Day" : "Night"
            on: q.modeSetting !== "auto"
            sub: q.modeSetting === "auto" ? "by the clock" : "stays " + q.modeSetting
            onClicked: q.modeClicked()
        }
        Tile {
            glyph: "bell"; glyphW: 7; glyphH: 8
            label: "Quiet"
            on: q.quiet
            sub: !q.quiet ? "off" : q.held > 0 ? q.held + " held" : q.quietUntil !== "" ? "till " + q.quietUntil : "on"
            onClicked: q.quietToggled()
        }
        Tile {
            glyph: "note"; glyphW: 7; glyphH: 8
            label: "Sounds"
            on: q.sounds
            sub: q.sounds ? "on" : "off"
            onClicked: q.soundsToggled()
        }
        Tile {
            glyph: "wind"; glyphW: 9; glyphH: 7
            label: "Ambience"
            on: q.ambience
            sub: !q.ambience ? "off" : q.quiet ? "held by quiet" : q.day ? "the breeze" : "wind, candles"
            onClicked: q.ambienceToggled()
        }
        Tile {
            glyph: "lantern"; glyphW: 7; glyphH: 8
            label: "Night light"
            on: q.nightLight !== "off"
            sub: q.nightLight === "off" ? "off" : q.nightLight === "on" ? "on" : q.nightLightActive ? "on till dawn" : "at night"
            onClicked: q.nightLightClicked()
        }
        Tile {
            glyph: "eye"; glyphW: 9; glyphH: 7
            label: "Keep awake"
            on: q.awake
            sub: q.awake ? "no sleep" : "off"
            onClicked: q.awakeToggled()
        }
        Tile {
            objectName: "tile-power"
            glyph: "flame"; glyphW: 7; glyphH: 8
            label: "Power"
            on: q.power === "performance"
            sub: q.power === "" ? "none" : q.power === "saver" ? "saving" : q.power === "performance" ? "full fire" : "balanced"
            onClicked: q.powerClicked()
        }
        Tile {
            objectName: "tile-mic"
            glyph: "mic"; glyphW: 7; glyphH: 8
            label: "Microphone"
            on: q.hasMic && !q.micMuted
            sub: !q.hasMic ? "none" : q.micMuted ? "muted" : "listening"
            onClicked: q.micToggled()
        }
        Tile {
            objectName: "tile-airplane"
            visible: q.airplaneCan
            glyph: "plane"; glyphW: 9; glyphH: 7
            label: "Airplane"
            on: q.airplaneOn
            sub: q.airplaneOn ? "radios off" : "off"
            onClicked: q.airplaneToggled()
        }
        Tile {
            objectName: "tile-vpn"
            visible: q.vpns.length > 0
            glyph: "key"; glyphW: 9; glyphH: 7
            label: "VPN"
            on: q.vpnOn.length > 0
            sub: q.vpnOn.length ? q.vpnOn.join(", ") : q.vpns.length > 1 ? "off · " + q.vpns.length + " saved" : "off"
            onClicked: q.vpnToggled()
            onMore: q.vpnMore()
        }
        Tile {
            objectName: "tile-hotspot"
            visible: q.hotspotCan
            glyph: "beam"; glyphW: 9; glyphH: 7
            label: "Hotspot"
            on: q.hotspotOn
            sub: q.hotspotOn ? q.hotspotName : "off"
            onClicked: q.hotspotToggled()
        }
        Tile {
            objectName: "tile-rotate"
            visible: q.rotateCan
            glyph: "turn"; glyphW: 9; glyphH: 7
            label: "Rotation lock"
            on: q.rotateLocked
            sub: q.rotateLocked ? "held as it is" : "turns with you"
            onClicked: q.rotateToggled()
        }
        Tile {
            objectName: "tile-osk"
            visible: q.oskCan
            glyph: "keys"; glyphW: 9; glyphH: 7
            label: "Keys on screen"
            on: q.oskOn
            sub: q.oskOn ? "showing" : "hidden"
            onClicked: q.oskToggled()
        }
    }

    // -- sliders: sixteen-odd embers you can click, drag or scroll --
    component Slider: Item {
        id: sl
        property string glyph: "speaker"
        property int glyphW: 5
        property real value: 0.5
        property bool dim: false
        property string readout: Math.round(value * 100)
        signal moved(real v)
        signal glyphClicked()
        signal glyphMore()
        readonly property int cells: 26
        width: (q.artW - 2 * q.pad) * q.k
        height: q.sliderH * q.k
        property real shown: dim ? 0 : value
        Behavior on shown { enabled: q.animate && !drag.active; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
        readonly property int lit: Math.round(Math.min(1, shown) * cells)
        property real wheelAcc: 0

        Image {
            x: (7 - sl.glyphW) / 2 * q.k
            y: 3 * q.k
            source: "file://" + q.barDir + "/" + sl.glyph + ".png"
            smooth: false
            width: sl.glyphW * q.k; height: 7 * q.k
            opacity: sl.dim ? 0.45 : 1
            TapHandler { onTapped: sl.glyphClicked() }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: sl.glyphMore() }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }
        Item {
            id: track
            x: 11 * q.k; y: 2 * q.k
            width: sl.cells * 4 * q.k - q.k
            height: 9 * q.k
            Row {
                y: 2 * q.k
                spacing: q.k
                Repeater {
                    model: sl.cells
                    Rectangle {
                        required property int index
                        readonly property bool on: index < sl.lit
                        readonly property bool tip: on && index === sl.lit - 1
                        width: 3 * q.k; height: 5 * q.k
                        color: !on ? "#24262d" : tip ? "#f6b46a" : "#e8803f"
                        Rectangle { y: parent.height - q.k; width: parent.width; height: q.k; color: parent.on ? "#c7582e" : "#1b1b21" }
                    }
                }
            }
            function valueAt(px) { return Math.max(0, Math.min(1, Math.round(px / width * sl.cells) / sl.cells)) }
            TapHandler { onTapped: point => sl.moved(track.valueAt(point.position.x)) }
            DragHandler {
                id: drag
                target: null
                xAxis.enabled: true; yAxis.enabled: false
                onCentroidChanged: if (active) sl.moved(track.valueAt(centroid.position.x))
            }
            WheelHandler {
                onWheel: event => {
                    sl.wheelAcc += event.angleDelta.y
                    const n = sl.wheelAcc >= 120 ? Math.floor(sl.wheelAcc / 120) : sl.wheelAcc <= -120 ? -Math.floor(-sl.wheelAcc / 120) : 0
                    sl.wheelAcc -= n * 120
                    if (n !== 0) sl.moved(Math.max(0, Math.min(1, sl.value + n * 0.05)))
                }
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }
        Text {
            anchors.right: parent.right
            y: 2 * q.k; height: 9 * q.k
            verticalAlignment: Text.AlignVCenter
            text: sl.readout
            color: sl.dim ? "#c7582e" : q.text1
            font.family: q.fontFamily; font.pixelSize: Math.round(11 * q.fontScale); font.bold: q.fontBold
            renderType: Text.NativeRendering
        }
    }

    Column {
        x: q.pad * q.k
        y: (q.pad + q.headH + 3 + q.tilesH + 5) * q.k
        Slider {
            glyph: "speaker"; glyphW: 5
            value: Math.min(1, q.volume)
            dim: q.muted
            readout: q.muted ? "mute" : Math.round(q.volume * 100)
            onMoved: v => q.volumeSet(v)
            onGlyphClicked: q.muteToggled()
            onGlyphMore: q.soundMore()          // a right click: pick the speakers or the mic
        }
        Slider {
            visible: q.brightness >= 0
            glyph: "sun"; glyphW: 7
            value: Math.max(0, q.brightness)
            onMoved: v => q.brightnessSet(Math.max(0.02, v))
        }
    }

    // -- the music --
    Item {
        visible: q.hasPlayer
        x: q.pad * q.k
        y: (q.artH - q.pad - q.mediaH) * q.k
        width: (q.artW - 2 * q.pad) * q.k
        height: q.mediaH * q.k
        Rectangle { y: -3 * q.k; width: parent.width; height: q.k; color: "#1b1b21" }
        Text {
            y: 2 * q.k
            width: parent.width - 34 * q.k
            text: q.title.length ? q.title : "something is playing"
            elide: Text.ElideRight
            color: q.text1
            font.family: q.fontFamily; font.pixelSize: Math.round(12 * q.fontScale); font.bold: q.fontBold
            renderType: Text.NativeRendering
        }
        Text {
            y: 11 * q.k
            width: parent.width - 34 * q.k
            text: q.artist
            elide: Text.ElideRight
            color: q.text2
            font.family: q.fontFamily; font.pixelSize: Math.round(11 * q.fontScale)
            renderType: Text.NativeRendering
        }
        Row {
            anchors.right: parent.right
            y: 3 * q.k
            spacing: 2 * q.k
            Repeater {
                model: [
                    { g: "prev", on: q.canPrev, act: 0 },
                    { g: q.playing ? "pause" : "play", on: true, act: 1 },
                    { g: "next", on: q.canNext, act: 2 }
                ]
                Item {
                    required property var modelData
                    width: 9 * q.k; height: 9 * q.k
                    opacity: modelData.on ? 1 : 0.35
                    Rectangle {
                        anchors.fill: parent
                        color: btnTap.pressed ? "#3b2f22" : btnHover.hovered ? "#24262d" : "transparent"
                    }
                    Image {
                        x: 2 * q.k; y: 2 * q.k
                        source: "file://" + q.barDir + "/" + modelData.g + ".png"
                        smooth: false
                        width: 5 * q.k; height: 5 * q.k
                    }
                    HoverHandler { id: btnHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        id: btnTap
                        onTapped: {
                            if (!parent.modelData.on) return
                            if (parent.modelData.act === 0) q.previous()
                            else if (parent.modelData.act === 1) q.playPause()
                            else q.next()
                        }
                    }
                }
            }
        }
        // How far through: a thread of light, ember where it has burned.
        Item {
            visible: q.progress >= 0
            y: 23 * q.k
            width: parent.width; height: 2 * q.k
            Rectangle { y: q.k / 2; width: parent.width; height: q.k; color: "#24262d" }
            Rectangle {
                y: q.k / 2
                width: Math.round(parent.width * Math.max(0, Math.min(1, q.progress)) / q.k) * q.k
                height: q.k
                color: "#c7582e"
            }
            Rectangle {
                x: Math.round(parent.width * Math.max(0, Math.min(1, q.progress)) / q.k) * q.k - q.k
                width: q.k; height: 2 * q.k
                color: "#f6b46a"
            }
        }
    }
}
