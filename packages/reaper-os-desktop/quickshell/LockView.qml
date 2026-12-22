// The lock screen's face: the living graveyard with the reaper asleep in the
// grass, a carved pixel clock in the sky and a notched password box in the
// dark ground. He stirs as you type, works while your password is checked,
// worries when it's wrong and wakes glad when it's right, and a short
// game-style scene plays as it opens (LockCutIn.qml). Every word and
// shape is drawn from pixel sheets (art/lock_art.py) at the scene's own pixel
// size. Plain QtQuick, so it can be tried outside Quickshell; LockScreen.qml
// puts one on every screen and does the checking.
import QtQuick

FocusScope {
    id: lv

    property string share: "/usr/share/reaper-os"
    property var nightMeta: null
    property var dayMeta: null
    property var duskMeta: null
    property var dawnMeta: null
    property var sprites: null
    property int candles: 0             // the hill's keepsakes, as on the desktop
    property int flowers: 0
    property int keepsakeSeed: 0
    property bool snow: false
    property string season: "autumn"   // Scene.qml: the graveyard's season
    property string weather: ""          // Scene.qml: the weather outside
    property real weatherAmount: 1
    property bool flashes: true
    property string phase: "night"
    property string auth: "idle"        // idle | checking | failed | accepted
    property string notice: ""          // a line from the system, like too many tries
    property bool reduced: false
    property date now: new Date()
    property bool clock12: false        // 9:30, not 21:30 (the carved digits have no AM or PM)
    property string cutin: ""           // the scene to play when it opens (LockCutIn)
    // What came in while it was locked, by app: [{ app, count, urgent }].
    // Only who it's from and how many: what they say waits for the desktop.
    property var waiting: []
    // What's playing: { title, artist, playing, canPrev, canNext }, or null.
    property var media: null
    // The laptop's battery in percent, or -1 on a desktop; whether it's charging.
    property int battery: -1
    property bool charging: false
    // A touchscreen: a tap brings up keys on the screen to type the password
    // with, for a 2-in-1 folded into a tablet (OskPanel.qml, typing straight
    // into the entry here, not through wtype).
    property bool touch: false
    property bool keysShown: false
    // At sign-in (greeter.qml): whose account, above the entry, and whether
    // Up and Down step to another one.
    property string who: ""
    property bool whoSteps: false
    signal whoStep(int d)
    signal mediaPrevious()
    signal mediaToggle()
    signal mediaNext()
    signal submitted(string password)
    signal skipped()                    // a key or a click during the cut-in
    signal cutinDone()                  // the cut-in played to its end

    // The same scale as the scene, so text and art share pixels: a whole
    // number of real pixels per art pixel, also with fractional scaling.
    readonly property real dpr: { const w = Window.window; return Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1) }
    readonly property real k: Math.max(1, Math.ceil(Math.max(width * dpr / 480, height * dpr / 270))) / dpr
    readonly property string sheets: "file://" + share + "/lock/"
    property string typed: ""
    property bool stirring: false
    readonly property int maxDots: 16

    readonly property string mood: auth === "accepted" ? "excited"
                                 : auth === "failed" ? "concerned"
                                 : auth === "checking" ? "working"
                                 : stirring ? "curious" : "sleeping"

    focus: true
    Component.onCompleted: forceActiveFocus()

    function submit() {
        if (auth !== "idle" || typed.length === 0) return
        submitted(typed)
    }

    Keys.onPressed: event => {
        event.accepted = true
        if (auth === "accepted") { if (!event.isAutoRepeat) skipped(); return }
        if (auth === "checking") return
        if (whoSteps && (event.key === Qt.Key_Up || event.key === Qt.Key_Down)) {
            typed = ""
            whoStep(event.key === Qt.Key_Up ? -1 : 1)
            return
        }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            submit()
        } else if (event.key === Qt.Key_Escape
                   || (event.key === Qt.Key_U && (event.modifiers & Qt.ControlModifier))) {
            typed = ""
        } else if (event.key === Qt.Key_Backspace) {
            typed = (event.modifiers & Qt.ControlModifier) ? "" : typed.slice(0, -1)
        } else if (event.text.length > 0 && event.text.charCodeAt(0) >= 32
                   && !(event.modifiers & (Qt.ControlModifier | Qt.MetaModifier))) {
            typed += event.text
        } else {
            return
        }
        poked()
    }
    function poked() {
        stirring = true
        stir.restart()
        blink.restart()
        caret.opacity = 1
    }
    // A key from the keys on the screen, as the wtype arguments it carries.
    function oskKey(args) {
        if (auth === "accepted") { skipped(); return }
        if (auth === "checking" || args.indexOf("ctrl") >= 0) return
        if (args[0] === "--") typed += args[1]
        else if (args[1] === "BackSpace") typed = typed.slice(0, -1)
        else if (args[1] === "space") typed += " "
        else if (args[1] === "Escape") typed = ""
        else if (args[1] === "Return") { submit(); return }
        else return
        poked()
    }

    onAuthChanged: {
        if (auth === "failed") {
            typed = ""
            if (!reduced) shake.restart()
        }
    }

    Timer { id: stir; interval: 3000; onTriggered: lv.stirring = false }
    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: lv.now = new Date()
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.BlankCursor
        onPressed: {
            lv.forceActiveFocus()
            if (lv.auth === "accepted") lv.skipped()
            else if (lv.touch) lv.keysShown = true
        }
    }

    DayNight {
        id: scenes
        anchors.fill: parent
        share: lv.share
        nightMeta: lv.nightMeta
        dayMeta: lv.dayMeta
        duskMeta: lv.duskMeta
        dawnMeta: lv.dawnMeta
        sprites: lv.sprites
        day: lv.phase === "day"
        phase: lv.phase
        duration: lv.reduced ? 0 : 3200
        running: true
        mood: lv.mood
        candles: lv.candles
        flowers: lv.flowers
        keepsakeSeed: lv.keepsakeSeed
        snow: lv.snow
        season: lv.season
        weather: lv.weather
        weatherAmount: lv.weatherAmount
        flashes: lv.flashes
    }

    // Night presses in from the top and the bottom, in ordered-dither steps.
    Item {
        width: Math.ceil(lv.width / lv.k)
        height: 48
        y: 48 * lv.k
        transform: Scale { xScale: lv.k; yScale: -lv.k }
        Image {
            anchors.fill: parent
            source: lv.sheets + "shade.png"
            fillMode: Image.Tile
            smooth: false
            opacity: lv.phase === "day" ? 0.75 : 1
        }
    }
    Item {
        width: Math.ceil(lv.width / lv.k)
        height: 48
        y: lv.height - 48 * lv.k
        scale: lv.k
        transformOrigin: Item.TopLeft
        Image {
            anchors.fill: parent
            source: lv.sheets + "shade.png"
            fillMode: Image.Tile
            smooth: false
        }
    }

    // Everything drawn over the graveyard comes in a pixel at a time, and
    // goes the same way when he wakes.
    Item {
        id: ui
        anchors.fill: parent
        property real shown: 0
        Component.onCompleted: shown = 1
        Behavior on shown { NumberAnimation { duration: lv.reduced ? 0 : 520; easing.type: Easing.OutCubic } }
        states: State {
            when: lv.auth === "accepted"
            PropertyChanges { target: ui; shown: 0 }
        }
        layer.enabled: shown < 1
        layer.effect: DitherEffect { progress: ui.shown; cell: lv.k; axis: Qt.point(0, 0.5) }

        PixelText {
            id: clock
            anchors.horizontalCenter: parent.horizontalCenter
            y: 14 * lv.k
            text: Qt.formatDateTime(lv.now, lv.clock12 ? "h:mm" : "hh:mm")
            sheet: lv.sheets + "clock.png"
            chars: "0123456789:"
            cellW: 11
            cellH: 15
            k: lv.k
        }
        // Under a pale dawn or day sky the stone-grey date would vanish:
        // it sits on a dark slab then, like the line of what's playing.
        Rectangle {
            objectName: "date-slab"
            visible: lv.phase !== "night"
            x: date.x - 3 * lv.k; y: date.y - 2 * lv.k
            width: date.width + 6 * lv.k; height: date.height + 4 * lv.k
            color: "#131217"; opacity: 0.8
        }
        PixelText {
            id: date
            anchors.horizontalCenter: parent.horizontalCenter
            y: clock.y + 19 * lv.k
            text: Qt.formatDateTime(lv.now, "dddd d MMMM")
            sheet: lv.sheets + "font.png"
            chars: " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:'-?!/"
            row: 1
            k: lv.k
        }

        // What's waiting: a line for each app, the most recent first, three
        // at most, then how many more, on a dark slab so the branches behind
        // don't break the letters up.
        Rectangle {
            objectName: "waiting-slab"
            visible: waitingList.visible
            x: waitingList.x - 4 * lv.k; y: waitingList.y - 3 * lv.k
            width: waitingList.width + 8 * lv.k; height: waitingList.height + 6 * lv.k
            color: "#131217"; opacity: 0.85
            Rectangle { y: parent.height - lv.k; width: parent.width; height: lv.k; color: "#3b3533" }
        }
        Column {
            id: waitingList
            objectName: "waiting"
            anchors.horizontalCenter: parent.horizontalCenter
            y: clock.y + 31 * lv.k
            spacing: 3 * lv.k
            visible: lv.waiting.length > 0
            Repeater {
                model: lv.waiting.slice(0, lv.waiting.length > 3 ? 2 : 3)
                PixelText {
                    required property var modelData
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: modelData.count + " from " + modelData.app
                    sheet: lv.sheets + "font.png"
                    chars: " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:'-?!/"
                    row: modelData.urgent ? 2 : 0
                    k: lv.k
                }
            }
            PixelText {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: lv.waiting.length > 3
                readonly property int rest: lv.waiting.slice(2).reduce((n, w) => n + w.count, 0)
                text: "and " + rest + " more"
                sheet: lv.sheets + "font.png"
                chars: " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:'-?!/"
                row: 1
                k: lv.k
            }
        }

        // The battery, top right on a laptop: a pixel cell that empties, ember
        // while it charges, rust at 20% and under, and the number beside it.
        Row {
            objectName: "battery"
            visible: lv.battery >= 0
            x: lv.width - width - 8 * lv.k
            y: 8 * lv.k
            spacing: 3 * lv.k
            PixelText {
                objectName: "battery-level"
                text: String(Math.max(0, Math.min(100, lv.battery)))
                sheet: lv.sheets + "font.png"
                chars: " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:'-?!/"
                row: lv.battery <= 20 && !lv.charging ? 2 : 1
                k: lv.k
            }
            Item {
                width: 11 * lv.k; height: 6 * lv.k
                readonly property color ink: lv.charging ? "#e8803f" : lv.battery <= 20 ? "#c7582e" : "#cdb89c"
                // outline, nub, and the fill: up to 7 art pixels, never empty while there's charge
                Rectangle { x: 0; y: 0; width: 10 * lv.k; height: lv.k; color: parent.ink }
                Rectangle { x: 0; y: 5 * lv.k; width: 10 * lv.k; height: lv.k; color: parent.ink }
                Rectangle { x: 0; y: 0; width: lv.k; height: 6 * lv.k; color: parent.ink }
                Rectangle { x: 9 * lv.k; y: 0; width: lv.k; height: 6 * lv.k; color: parent.ink }
                Rectangle { x: 10 * lv.k; y: 2 * lv.k; width: lv.k; height: 2 * lv.k; color: parent.ink }
                Rectangle {
                    objectName: "battery-fill"
                    readonly property int cells: lv.battery > 0 ? Math.max(1, Math.round(7 * Math.min(100, lv.battery) / 100)) : 0
                    x: lv.k + lv.k; y: 2 * lv.k
                    width: cells * lv.k; height: 2 * lv.k
                    visible: cells > 0
                    color: parent.ink
                }
            }
        }

        // What's playing, just above the entry: the title and artist in the
        // lock's own letters, and back, play or pause, and next. A title in a
        // script the letters can't draw says only that music is playing.
        Rectangle {
            objectName: "media-slab"
            visible: mediaRow.visible
            x: mediaRow.x - 4 * lv.k; y: mediaRow.y - 3 * lv.k
            width: mediaRow.width + 8 * lv.k; height: mediaRow.height + 6 * lv.k
            color: "#131217"; opacity: 0.85
            Rectangle { y: parent.height - lv.k; width: parent.width; height: lv.k; color: "#3b3533" }
        }
        Row {
            id: mediaRow
            objectName: "media"
            readonly property string glyphs: " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:'-?!/"
            // Accents come off (Beyoncé reads BEYONCE); a line that's mostly
            // letters the sheet lacks isn't shown as blanks.
            function drawable(t) {
                const plain = String(t || "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[–—]/g, "-").toUpperCase()
                let known = 0, letters = 0
                for (const c of plain) if (c !== " ") { letters++; if (glyphs.indexOf(c) >= 0) known++ }
                return letters > 0 && known / letters >= 0.6 ? plain : ""
            }
            readonly property string line: {
                const m = lv.media
                if (!m) return ""
                const t = drawable(m.title), a = drawable(m.artist)
                const s = t && a ? t + " - " + a : t || (m.playing ? "music playing" : "music paused")
                return s.length > 36 ? s.slice(0, 34).trim() + ".." : s
            }
            visible: !!lv.media
            anchors.horizontalCenter: parent.horizontalCenter
            y: box.y - 13 * lv.k
            spacing: 4 * lv.k
            MediaIcon { objectName: "media-prev"; kind: "prev"; usable: !!(lv.media && lv.media.canPrev); onPressed: lv.mediaPrevious() }
            MediaIcon { objectName: "media-toggle"; kind: lv.media && lv.media.playing ? "pause" : "play"; usable: true; onPressed: lv.mediaToggle() }
            MediaIcon { objectName: "media-next"; kind: "next"; usable: !!(lv.media && lv.media.canNext); onPressed: lv.mediaNext() }
            PixelText {
                objectName: "media-line"
                text: mediaRow.line
                sheet: lv.sheets + "font.png"
                chars: mediaRow.glyphs
                row: lv.media && lv.media.playing ? 0 : 1
                k: lv.k
            }
        }

        // Whose account, at sign-in: the name in the lock's letters, with
        // arrows when there's more than one to step through.
        Row {
            objectName: "who"
            visible: lv.who.length > 0 && !mediaRow.visible
            anchors.horizontalCenter: parent.horizontalCenter
            y: box.y - 11 * lv.k
            spacing: 4 * lv.k
            MediaIcon { objectName: "who-back"; visible: lv.whoSteps; kind: "left"; usable: true; onPressed: { lv.typed = ""; lv.whoStep(-1) } }
            PixelText {
                objectName: "who-name"
                text: lv.who.toUpperCase().replace(/[^A-Z0-9 .,:'?!/-]/g, "-")
                sheet: lv.sheets + "font.png"; chars: " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:'-?!/"
                row: 0; k: lv.k
            }
            MediaIcon { objectName: "who-next"; visible: lv.whoSteps; kind: "play"; usable: true; onPressed: { lv.typed = ""; lv.whoStep(1) } }
        }

        Item {
            id: box
            width: 104 * lv.k
            height: 15 * lv.k
            x: Math.round((lv.width - width) / 2 / lv.k) * lv.k + shakeX * lv.k
            // Above the keys on the screen while they show.
            y: Math.round((lv.height - (keys.visible ? keys.height : 0)) / lv.k - 42) * lv.k
            property int shakeX: 0

            SequentialAnimation {
                id: shake
                PropertyAction { target: box; property: "shakeX"; value: 3 }
                PauseAnimation { duration: 50 }
                PropertyAction { target: box; property: "shakeX"; value: -3 }
                PauseAnimation { duration: 50 }
                PropertyAction { target: box; property: "shakeX"; value: 2 }
                PauseAnimation { duration: 50 }
                PropertyAction { target: box; property: "shakeX"; value: -1 }
                PauseAnimation { duration: 50 }
                PropertyAction { target: box; property: "shakeX"; value: 0 }
            }

            Image {
                anchors.fill: parent
                source: lv.sheets + "entry.png"
                smooth: false
            }
            PixelText {
                visible: lv.typed.length === 0 && lv.auth === "idle"
                anchors.centerIn: parent
                text: "he sleeps. wake him"
                sheet: lv.sheets + "font.png"
                chars: " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:'-?!/"
                row: 1
                k: lv.k
            }
            Row {
                x: 5 * lv.k
                y: 5 * lv.k
                spacing: lv.k
                Repeater {
                    model: Math.min(lv.typed.length, lv.maxDots)
                    delegate: Image {
                        width: 5 * lv.k
                        height: 5 * lv.k
                        source: lv.sheets + "bullet.png"
                        smooth: false
                    }
                }
                // An ember caret that blinks while you type.
                Rectangle {
                    id: caret
                    width: lv.k
                    height: 5 * lv.k
                    color: "#e8803f"
                    // Blinks by its opacity, so the binding that hides it once
                    // the entry is empty is never written over.
                    visible: lv.typed.length > 0
                    Timer {
                        id: blink
                        interval: 530
                        repeat: true
                        running: lv.typed.length > 0 && lv.auth === "idle"
                        onTriggered: caret.opacity = caret.opacity > 0 ? 0 : 1
                        onRunningChanged: caret.opacity = 1
                    }
                }
            }
        }

        PixelText {
            anchors.horizontalCenter: parent.horizontalCenter
            y: box.y + 19 * lv.k
            visible: text.length > 0
            text: lv.notice.length > 0 ? lv.notice
                : lv.auth === "failed" ? "not you. try again"
                : lv.auth === "checking" ? "he stirs..."
                : ""
            sheet: lv.sheets + "font.png"
            chars: " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:'-?!/"
            row: lv.notice.length > 0 ? 3 : lv.auth === "failed" ? 2 : 1
            k: lv.k
        }
    }

    OskPanel {
        id: keys
        objectName: "lock-keys"
        visible: lv.touch && lv.keysShown && lv.auth !== "accepted"
        anchors.bottom: parent.bottom
        width: parent.width; height: implicitHeight
        animate: !lv.reduced
        onSend: args => lv.oskKey(args)
        onHide: lv.keysShown = false
    }

    // A 5x5 pixel button: back, play, pause or next, in cream, dim when it
    // can't be used. The pointer shows over it, though it's hidden elsewhere.
    component MediaIcon: Item {
        id: mi
        property string kind: "play"
        property bool usable: true
        signal pressed()
        width: 5 * lv.k; height: 6 * lv.k
        // Each icon as rows of art pixels, "#" lit.
        readonly property var art: ({
            prev: ["#...#", "#..##", "#.###", "#..##", "#...#"],
            play: [".#...", ".##..", ".###.", ".##..", ".#..."],
            left: ["...#.", "..##.", ".###.", "..##.", "...#."],
            pause: [".#.#.", ".#.#.", ".#.#.", ".#.#.", ".#.#."],
            next: ["#...#", "##..#", "###.#", "##..#", "#...#"]
        })
        Repeater {
            model: 25
            Rectangle {
                required property int index
                readonly property int cx: index % 5
                readonly property int cy: Math.floor(index / 5)
                visible: mi.art[mi.kind][cy].charAt(cx) === "#"
                x: cx * lv.k; y: cy * lv.k
                width: lv.k; height: lv.k
                color: mi.usable ? (hover.hovered ? "#e8803f" : "#ebcfb1") : "#5d534f"
            }
        }
        HoverHandler { id: hover; cursorShape: mi.usable ? Qt.PointingHandCursor : Qt.ArrowCursor }
        TapHandler { enabled: mi.usable; onTapped: mi.pressed() }
    }

    // When it opens, one short game-style scene with the reaper in the lead.
    LockCutIn {
        objectName: "cutin"
        backdrop: scenes
        onFinished: lv.cutinDone()
        anchors.fill: parent
        share: lv.share
        k: lv.k
        phase: lv.phase
        now: lv.now
        scene: lv.auth === "accepted" && !lv.reduced ? lv.cutin : ""
    }
}
