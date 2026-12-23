// The first-boot welcome: four short pages with the reaper beside them.
//   1 who he is   2 day and night   3 the keys that matter   4 sound
// Right, Enter or Space goes on, Left goes back, Esc skips the rest. On the
// day-and-night and sound pages Up and Down (or a click) pick a choice; the
// choice is applied as you pick it, so skipping keeps what you chose.
// Pure QtQuick: Welcome.qml wires it to the desktop, so it can be previewed alone.
import QtQuick

FocusScope {
    id: w
    // Fonts and text size from Look.qml, through the window that holds
    // this; plain monospace when it is shown on its own.
    property string fontFamily: "monospace"
    property real fontScale: 1
    property string titleFamily: fontFamily
    property real titleScale: fontScale
    // Pixel fonts have no bold, and a made-up one smears them.
    property bool fontBold: true
    property string share: "/usr/share/reaper-os"
    property var reaperMeta: ({ cell: [72, 60], moods: { idle: { frames: 16, fps: 6 } } })
    property real reveal: 1
    property bool animate: true
    property int page: 0
    property string modeSetting: "auto"    // auto | day | night
    property bool soundOn: false
    property bool ambienceOn: false
    signal modeChosen(string id)
    signal soundChosen(bool ui, bool ambience)
    signal finished()

    readonly property int pages: 4
    // Screen pixels per art pixel: 2, or with fractional scaling the nearest
    // whole number of real pixels (3 at 125%), so every pixel stays even.
    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    readonly property int artW: 300
    // Taller with bigger text, so the words never run into the footer.
    readonly property int artH: 132 + Math.max(0, Math.round((fontScale - 1) * 110))
    // The choices and the key caps are drawn to size, so they grow with the
    // text only so far; the welcome's words and the title grow all the way.
    readonly property real tightScale: Math.min(fontScale, 1.15)
    width: artW * k
    height: artH * k

    readonly property color ink: "#131217"
    readonly property color edge: "#5d534f"
    readonly property color text1: "#ebcfb1"
    readonly property color text2: "#87776d"
    readonly property color ember: "#c7582e"
    readonly property color ochre: "#bd8e59"

    readonly property var modes: [
        { id: "auto", name: "Follow the clock", hint: "dawn, day, dusk and night by the hour" },
        { id: "day", name: "Always day", hint: "the graveyard in daylight" },
        { id: "night", name: "Always night", hint: "moon, storm cloud and candles" }
    ]
    readonly property var sounds: [
        { ui: false, amb: false, name: "Silence", hint: "no sound at all (you can change it later)" },
        { ui: true, amb: false, name: "Quiet clicks", hint: "soft sounds for panels, notifications, the lock" },
        { ui: true, amb: true, name: "Clicks and the graveyard", hint: "and wind with candle crackle, very low" }
    ]
    readonly property var keys: [
        ["Super Space", "find an app or an action"],
        ["Super Enter", "a terminal"],
        ["Super A", "quick settings"],
        ["Super L", "lock; he sleeps till you're back"],
        ["Super Esc", "log out, restart, shut down"],
        ["Super /", "every other key"]
    ]
    readonly property int soundIndex: soundOn ? (ambienceOn ? 2 : 1) : 0
    readonly property int modeIndex: Math.max(0, ["auto", "day", "night"].indexOf(modeSetting))

    function next() { if (page < pages - 1) page += 1; else finished() }
    function back() { if (page > 0) page -= 1 }
    function pick(d) {
        if (page === 1) {
            const i = (modeIndex + d + modes.length) % modes.length
            modeSetting = modes[i].id; modeChosen(modeSetting)
        } else if (page === 3) {
            const i = (soundIndex + d + sounds.length) % sounds.length
            setSound(i)
        }
    }
    function setSound(i) {
        soundOn = sounds[i].ui; ambienceOn = sounds[i].amb
        soundChosen(soundOn, ambienceOn)
    }

    focus: true
    Keys.onPressed: event => {
        const key = event.key
        if (key === Qt.Key_Right || key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space || key === Qt.Key_Tab) next()
        else if (key === Qt.Key_Left || key === Qt.Key_Backtab) back()
        else if (key === Qt.Key_Down || key === Qt.Key_J) pick(1)
        else if (key === Qt.Key_Up || key === Qt.Key_K) pick(-1)
        else if (key === Qt.Key_Escape) finished()
        else return
        event.accepted = true
    }

    transform: Translate { y: -Math.round((1 - w.reveal) * 8) * w.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: w.reveal; cell: w.k; axis: Qt.point(0.5, 0.8) }

    // The frame, as the other panels draw it.
    PixelFrame { k: w.k; fill: w.ink; edge: w.edge }

    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds }

    // He reacts to the page: glad to meet you, curious about the sky,
    // working through the keys, and asleep if you pick silence.
    ReaperSprite {
        id: him
        x: 6 * w.k; y: (w.artH - 60 - 10) * w.k
        k: w.k
        dir: w.share + "/companion"
        meta: w.reaperMeta
        playing: w.animate
        mood: w.page === 0 ? "excited"
            : w.page === 1 ? "curious"
            : w.page === 2 ? "working"
            : (w.soundOn ? "idle" : "sleeping")
    }
    // The grass line he stands on.
    Rectangle { x: 4 * w.k; y: (w.artH - 12) * w.k; width: 76 * w.k; height: w.k; color: "#2f3641" }

    readonly property int textX: 86
    readonly property int textW: artW - textX - 8

    Text {
        id: title
        x: w.textX * w.k; y: 10 * w.k
        width: w.textW * w.k
        text: ["He's been waiting for you.", "Day or night?", "The keys that matter", "Do you want sound?"][w.page]
        color: w.text1
        font.family: w.titleFamily; font.pixelSize: Math.round(18 * w.titleScale); font.bold: w.fontBold && (w.titleFamily === w.fontFamily)
        renderType: Text.NativeRendering
    }
    Text {
        x: w.textX * w.k; y: Math.max(24 * w.k, title.y + title.height + 3 * w.k)
        width: w.textW * w.k
        wrapMode: Text.WordWrap
        lineHeight: 1.15
        visible: w.page === 0
        text: "Welcome to Reaper OS. He keeps watch over this machine from the hill: "
            + "he looks up when something needs you, worries when the battery runs low, "
            + "and falls asleep when you leave.\n\nA few quick choices and the graveyard is yours."
        color: w.text2
        font.family: w.fontFamily; font.pixelSize: Math.round(13 * w.fontScale)
        renderType: Text.NativeRendering
    }

    // Choices for pages 1 and 3: an ember marks the one that's set.
    component Choice: Item {
        id: c
        property string name
        property string hint
        property bool current
        signal picked()
        width: w.textW * w.k
        height: 22 * w.k
        PixelFrame { k: w.k; steps: [2, 1]; fill: c.current ? "#1f1d22" : "transparent"; edge: c.current ? "#3b3533" : fill; lip: "transparent" }
        Rectangle {
            x: 4 * w.k; y: (c.height - 3 * w.k) / 2
            width: 3 * w.k; height: 3 * w.k
            color: c.current ? w.ember : "#3b3533"
        }
        Text {
            x: 12 * w.k; y: 3 * w.k
            text: c.name
            color: c.current ? w.text1 : w.text2
            font.family: w.fontFamily; font.pixelSize: Math.round(14 * w.tightScale); font.bold: w.fontBold && (c.current)
            renderType: Text.NativeRendering
        }
        Text {
            x: 12 * w.k; y: 12 * w.k
            text: c.hint
            color: "#6b5f59"
            font.family: w.fontFamily; font.pixelSize: Math.round(11 * w.tightScale)
            renderType: Text.NativeRendering
        }
        TapHandler { onTapped: c.picked() }
    }

    Column {
        x: w.textX * w.k; y: 26 * w.k
        spacing: 2 * w.k
        visible: w.page === 1
        Repeater {
            model: w.modes
            Choice {
                required property var modelData
                required property int index
                name: modelData.name; hint: modelData.hint
                current: index === w.modeIndex
                onPicked: { w.modeSetting = modelData.id; w.modeChosen(modelData.id) }
            }
        }
    }

    Column {
        x: w.textX * w.k; y: 25 * w.k
        spacing: 2 * w.k
        visible: w.page === 2
        Repeater {
            model: w.keys
            Item {
                required property var modelData
                width: w.textW * w.k; height: 12 * w.k
                Rectangle {
                    id: cap
                    width: Math.max(46 * w.k, capText.implicitWidth + 6 * w.k); height: 10 * w.k
                    color: "transparent"
                    PixelFrame { k: w.k; steps: [1]; fill: "#1f1d22"; edge: "#3b3533"; lip: "transparent" }
                    Text {
                        id: capText
                        anchors.centerIn: parent
                        text: modelData[0]
                        color: w.ochre
                        font.family: w.fontFamily; font.pixelSize: Math.round(12 * w.tightScale); font.bold: w.fontBold
                        renderType: Text.NativeRendering
                    }
                }
                Text {
                    x: cap.width + 6 * w.k; height: 10 * w.k
                    width: parent.width - x; elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    text: modelData[1]
                    color: w.text2
                    font.family: w.fontFamily; font.pixelSize: Math.round(13 * w.tightScale)
                    renderType: Text.NativeRendering
                }
            }
        }
    }

    Column {
        x: w.textX * w.k; y: 26 * w.k
        spacing: 2 * w.k
        visible: w.page === 3
        Repeater {
            model: w.sounds
            Choice {
                required property var modelData
                required property int index
                name: modelData.name; hint: modelData.hint
                current: index === w.soundIndex
                onPicked: w.setSound(index)
            }
        }
    }

    // Candles for the pages: the lit one is where you are. Then the way on.
    Row {
        x: w.textX * w.k; y: (w.artH - 14) * w.k
        spacing: 3 * w.k
        Repeater {
            model: w.pages
            Rectangle {
                required property int index
                width: 3 * w.k; height: (index === w.page ? 5 : 3) * w.k
                y: (index === w.page ? 0 : 2) * w.k
                color: index === w.page ? w.ember : index < w.page ? w.ochre : "#3b3533"
                TapHandler { onTapped: w.page = index }
            }
        }
    }
    Text {
        id: go
        objectName: "welcomeNext"
        anchors.right: parent.right; anchors.rightMargin: 8 * w.k
        y: (w.artH - 16) * w.k
        text: w.page === w.pages - 1 ? "begin  >" : "enter  >"
        color: w.page === w.pages - 1 ? w.ember : w.text1
        font.family: w.fontFamily; font.pixelSize: Math.round(14 * w.fontScale); font.bold: w.fontBold
        renderType: Text.NativeRendering
        TapHandler { onTapped: w.next() }
    }
    Text {
        anchors.right: go.left; anchors.rightMargin: 12 * w.k
        y: (w.artH - 16) * w.k
        visible: w.page < w.pages - 1
        text: "esc  skip"
        color: "#6b5f59"
        font.family: w.fontFamily; font.pixelSize: Math.round(12 * w.fontScale)
        renderType: Text.NativeRendering
        TapHandler { onTapped: w.finished() }
    }
}
