// The dashboard's face: the time in big gold pixel letters, a month
// calendar, the music that's playing with its cover drawn in big pixels, and
// the notifications that came in this session. Pure QtQuick, fed by
// Dashboard.qml, so it can be previewed and tested without Quickshell. Two
// screen pixels to the art pixel.
//
// The calendar: the arrows or a scroll move a month, a click on the month's
// name comes back to today, and so does Home. A click on a notification
// clears it; "clear" clears them all. Esc closes. Under the greeting, the
// weather: "add your town" until there is one, a click on it to change it.
import QtQuick

Item {
    id: d
    // Fonts and text size from Look.qml, through the window that holds
    // this; plain monospace when it is shown on its own.
    property string fontFamily: "monospace"
    property real fontScale: 1
    property string titleFamily: fontFamily
    property real titleScale: fontScale
    // Pixel fonts have no bold, and a made-up one smears them.
    property bool fontBold: true
    property string share: "/usr/share/reaper-os"
    property real reveal: 1
    property bool animate: true
    property date now: new Date()
    property bool clock12: false            // 9:30 pm, not 21:30
    property string who: ""
    // On the day the reaper met you, years on: said in place of the greeting.
    property string occasion: ""

    // The music: hasPlayer, title, artist, art (a URL), playing, position and
    // length in seconds (length 0 when unknown).
    property bool hasPlayer: false
    property string title: ""
    property string artist: ""
    property string art: ""
    property bool playing: false
    property real position: 0
    property real length: 0
    property bool canPrev: true
    property bool canNext: true
    property bool canSeek: true

    // How long the machine has been up, in seconds (-1 unknown).
    property real uptime: -1
    // The machine's vitals, each 0..1 (-1 unknown), and the heat in degrees C.
    property real cpu: -1
    property real mem: -1
    property string memText: ""
    property real disk: -1
    property string diskText: ""
    property real temp: -1
    property string netText: ""            // "1.2M in, 40K out" a second

    // The weather, once a town is named: state is "" (no town), finding,
    // looking, ok, failed or unknown (no such town); kind is the picture.
    property string weatherTown: ""
    property string weatherState: ""
    property int weatherTemp: 0
    property string weatherKind: ""
    property string weatherWord: ""
    property real weatherHi: NaN
    property real weatherLo: NaN
    signal townSet(string name)

    // The notifications: [{ app, summary, body, urgency, at }], newest first.
    property var notes: []

    signal previous()
    signal playPause()
    signal next()
    signal seek(real seconds)
    signal noteCleared(int index)
    signal allCleared()
    signal closeRequested()

    // Screen pixels per art pixel: 2, or with fractional scaling the nearest
    // whole number of real pixels (3 at 125%), so every pixel stays even.
    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    readonly property int pad: 6
    readonly property int artW: 300
    readonly property int colW: 140
    readonly property int headH: 17
    readonly property int bodyY: pad + headH + 6
    readonly property int bodyH: 112
    readonly property int vitalsH: 14
    readonly property int artH: bodyY + bodyH + 4 + vitalsH + pad
    width: artW * k
    height: artH * k

    readonly property color ink: "#131217"
    readonly property color edge: "#5d534f"
    readonly property color text1: "#ebcfb1"
    readonly property color text2: "#87776d"
    readonly property color ember: "#c7582e"
    readonly property color gold: "#dcb57e"
    readonly property string dir: share + "/lock/cutin/"
    readonly property string chars: " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!?.,:'-+"

    transform: Translate { y: -Math.round((1 - d.reveal) * 6) * d.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: d.reveal; cell: d.k; axis: Qt.point(0.5, 0.2) }

    PixelFrame { k: d.k; fill: d.ink; edge: d.edge }
    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds }

    focus: true
    Keys.onEscapePressed: d.closeRequested()
    Keys.onLeftPressed: d.month -= 1
    Keys.onRightPressed: d.month += 1
    Keys.onPressed: e => { if (e.key === Qt.Key_Home) { d.month = 0; e.accepted = true } }

    component Small: Text {
        color: d.text2
        font.family: d.fontFamily; font.pixelSize: Math.round(11 * d.fontScale)
        renderType: Text.NativeRendering
    }
    // The dashboard is drawn to a fixed size, so where words sit between
    // pieces of the art they grow with the text size only so far.
    readonly property real tightScale: Math.min(fontScale, 1.15)

    // -- the time and the day --
    PixelText {
        x: d.pad * d.k; y: d.pad * d.k
        sheet: d.dir + "big.png"; chars: d.chars; cellW: 13; cellH: 17; k: d.k; row: 2
        text: Qt.formatDateTime(d.now, d.clock12 ? "h:mm" : "hh:mm")
    }
    Column {
        x: (d.pad + 13 * 5 + 6) * d.k
        y: (d.pad + 1) * d.k
        spacing: d.k
        Text {
            text: Qt.formatDateTime(d.now, d.clock12 ? "dddd AP" : "dddd").toLowerCase()
            color: d.text1
            font.family: d.fontFamily; font.pixelSize: Math.round(14 * d.tightScale); font.bold: d.fontBold
            renderType: Text.NativeRendering
        }
        Small {
            text: Qt.formatDateTime(d.now, "d MMMM yyyy").toLowerCase()
            font.pixelSize: Math.round(11 * d.tightScale)
        }
    }
    Small {
        objectName: "greeting"
        anchors.right: parent.right; anchors.rightMargin: d.pad * d.k
        y: (d.pad + 1) * d.k
        readonly property int hour: d.now.getHours()
        color: d.occasion.length > 0 ? d.gold : d.text2
        text: d.occasion.length > 0 ? d.occasion : (hour < 5 ? "still up" : hour < 12 ? "good morning" : hour < 17 ? "good afternoon" : hour < 22 ? "good evening" : "late again")
              + (d.who.length > 0 ? ", " + d.who : "")
    }
    // -- the weather --
    property bool townEditing: false
    function editTown() { townEditing = true; townInput.text = weatherTown; townInput.forceActiveFocus(); townInput.selectAll() }
    function doneTown(save) {
        if (save) d.townSet(townInput.text)
        townEditing = false
        d.forceActiveFocus()
    }
    Row {
        id: wxRow
        objectName: "weather"
        anchors.right: parent.right; anchors.rightMargin: d.pad * d.k
        y: (d.pad + 10) * d.k
        spacing: 3 * d.k
        visible: !d.townEditing
        readonly property bool shows: d.weatherState === "ok" || (d.weatherKind.length > 0 && d.weatherState === "looking")
        Image {
            visible: wxRow.shows && d.weatherKind.length > 0
            anchors.verticalCenter: parent.verticalCenter
            source: d.weatherKind.length ? "file://" + d.share + "/bar/wx-" + d.weatherKind + ".png" : ""
            width: 9 * d.k; height: 8 * d.k
            sourceSize: Qt.size(9, 8); smooth: false
        }
        Text {
            objectName: "weather-text"
            anchors.verticalCenter: parent.verticalCenter
            color: wh.hovered ? d.text1 : wxRow.shows ? d.text1 : d.text2
            font.family: d.fontFamily; font.pixelSize: Math.round(11 * d.fontScale); font.underline: wh.hovered
            renderType: Text.NativeRendering
            text: wxRow.shows
                ? d.weatherTemp + "\u00b0 " + d.weatherWord
                  + (!isNaN(d.weatherHi) && !isNaN(d.weatherLo) ? "  " + Math.round(d.weatherHi) + "/" + Math.round(d.weatherLo) : "")
                  + "  " + d.weatherTown.toLowerCase()
                : d.weatherState === "finding" ? "finding your town..."
                : d.weatherState === "looking" ? "looking at the sky..."
                : d.weatherState === "unknown" ? "no town called that; try again"
                : d.weatherState === "failed" ? "no weather right now" + (d.weatherTown ? " for " + d.weatherTown.toLowerCase() : "")
                : "weather: add your town"
            HoverHandler { id: wh; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: d.editTown() }
        }
    }
    Item {
        anchors.right: parent.right; anchors.rightMargin: d.pad * d.k
        y: (d.pad + 9) * d.k
        width: 110 * d.k; height: 10 * d.k
        visible: d.townEditing
        PixelFrame { k: d.k; steps: [1]; fill: "#1f1d22"; edge: d.ember; lip: "transparent" }
        TextInput {
            id: townInput
            objectName: "town"
            x: 4 * d.k; width: parent.width - 8 * d.k
            anchors.verticalCenter: parent.verticalCenter
            color: d.text1; selectionColor: "#8f3c29"; selectedTextColor: d.text1
            font.family: d.fontFamily; font.pixelSize: Math.round(11 * d.fontScale)
            maximumLength: 60
            clip: true
            Keys.onReturnPressed: d.doneTown(true)
            Keys.onEnterPressed: d.doneTown(true)
            Keys.onEscapePressed: d.doneTown(false)
            onActiveFocusChanged: if (!activeFocus && d.townEditing) d.doneTown(false)
            Text {
                visible: !parent.text.length
                text: "your town, then Enter (empty: none)"
                color: d.text2
                font: parent.font
                renderType: Text.NativeRendering
            }
        }
    }
    Rectangle { x: d.pad * d.k; y: (d.bodyY - 3) * d.k; width: (d.artW - 2 * d.pad) * d.k; height: d.k; color: "#1b1b21" }

    // -- the calendar --
    // month: how many months away from today's the calendar shows.
    property int month: 0
    readonly property date shown: new Date(now.getFullYear(), now.getMonth() + month, 1)
    // Monday first: the grid starts on the Monday on or before the 1st.
    readonly property int lead: (shown.getDay() + 6) % 7
    readonly property int days: new Date(shown.getFullYear(), shown.getMonth() + 1, 0).getDate()
    function dayAt(i) { return new Date(shown.getFullYear(), shown.getMonth(), i - lead + 1) }

    Item {
        id: cal
        objectName: "calendar"
        x: d.pad * d.k; y: d.bodyY * d.k
        width: d.colW * d.k; height: (10 + 8 + 12 * 6) * d.k

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            property real acc: 0
            onWheel: e => {
                acc += e.angleDelta.y
                while (acc >= 120) { acc -= 120; d.month -= 1 }
                while (acc <= -120) { acc += 120; d.month += 1 }
            }
        }

        component Arrow: Item {
            property string glyph: "<"
            signal hit()
            width: 10 * d.k; height: 10 * d.k
            Text {
                anchors.centerIn: parent
                text: parent.glyph
                color: a.hovered ? d.gold : d.text2
                font.family: d.fontFamily; font.pixelSize: Math.round(12 * d.fontScale); font.bold: d.fontBold
                renderType: Text.NativeRendering
            }
            HoverHandler { id: a }
            TapHandler { onTapped: parent.hit() }
        }
        Arrow { objectName: "prevMonth"; x: 0; glyph: "<"; onHit: d.month -= 1 }
        Arrow { objectName: "nextMonth"; x: cal.width - width; glyph: ">"; onHit: d.month += 1 }
        Text {
            objectName: "monthName"
            anchors.horizontalCenter: parent.horizontalCenter
            height: 10 * d.k
            verticalAlignment: Text.AlignVCenter
            text: Qt.formatDateTime(d.shown, "MMMM yyyy").toLowerCase()
            color: d.month === 0 ? d.text1 : d.gold
            font.family: d.fontFamily; font.pixelSize: Math.round(12 * d.fontScale); font.bold: d.fontBold
            renderType: Text.NativeRendering
            TapHandler { onTapped: d.month = 0 }
        }
        Repeater {
            model: ["m", "t", "w", "t", "f", "s", "s"]
            Small {
                required property string modelData
                required property int index
                x: index * 20 * d.k; y: 10 * d.k
                width: 20 * d.k; height: 8 * d.k
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                text: modelData
                color: index >= 5 ? "#8f3c29" : d.text2
            }
        }
        Repeater {
            model: 42
            Item {
                required property int index
                readonly property date day: d.dayAt(index)
                readonly property bool inMonth: day.getMonth() === d.shown.getMonth()
                readonly property bool today: day.toDateString() === d.now.toDateString()
                x: (index % 7) * 20 * d.k
                y: (18 + Math.floor(index / 7) * 12) * d.k
                width: 20 * d.k; height: 12 * d.k
                visible: index < 35 || d.lead + d.days > 35
                PixelFrame {
                    visible: parent.today
                    anchors.margins: d.k
                    k: d.k; steps: [1]
                    fill: d.ember; edge: "#8f3c29"; lip: "#e8803f"
                }
                Small {
                    anchors.centerIn: parent
                    text: parent.day.getDate()
                    color: parent.today ? "#f7e6cc" : parent.inMonth ? (index % 7 >= 5 ? "#bd8e59" : d.text1) : "#3a3a44"
                    font.bold: d.fontBold && (parent.today)
                }
            }
        }
    }

    // Under the calendar: tonight's moon and how long the machine has been up.
    readonly property string moon: {
        const age = (((now.getTime() - Date.UTC(2000, 0, 6, 18, 14)) / 86400000) % 29.530589 + 29.530589) % 29.530589
        return ["new moon", "waxing crescent", "first quarter", "waxing gibbous", "full moon",
                "waning gibbous", "last quarter", "waning crescent"][Math.floor(age / 29.530589 * 8 + 0.5) % 8]
    }
    function span(s) {
        const m = Math.floor(s / 60), h = Math.floor(m / 60), dd = Math.floor(h / 24)
        return dd > 0 ? dd + "d " + (h % 24) + "h" : h > 0 ? h + "h " + (m % 60) + "m" : m + "m"
    }
    Small {
        objectName: "moon"
        x: d.pad * d.k; y: (d.bodyY + 96) * d.k
        width: d.colW * d.k
        text: d.moon + (d.uptime >= 0 ? "  .  up " + d.span(d.uptime) : "")
        color: "#5d534f"
    }
    Small {
        objectName: "net"
        visible: d.netText.length > 0
        x: d.pad * d.k; y: (d.bodyY + 104) * d.k
        width: d.colW * d.k
        text: "network  " + d.netText
        color: "#5d534f"
    }

    // -- the music --
    readonly property int rx: pad + colW + 8
    readonly property int rw: artW - rx - pad
    function clock(s) {
        s = Math.max(0, Math.floor(s))
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }
    Item {
        id: music
        objectName: "music"
        x: d.rx * d.k; y: d.bodyY * d.k
        width: d.rw * d.k; height: 48 * d.k

        // The cover, read at 40x40 and drawn at 2x without smoothing: it
        // becomes pixel art like everything around it.
        Item {
            width: 42 * d.k; height: 42 * d.k
            PixelFrame { k: d.k; steps: [1]; fill: "#0b0a0d"; edge: d.edge; lip: "transparent" }
        }
        Image {
            x: d.k; y: d.k
            width: 40 * d.k; height: 40 * d.k
            visible: d.hasPlayer && d.art.length > 0 && status === Image.Ready
            source: d.hasPlayer ? d.art : ""
            sourceSize: Qt.size(40, 40)
            fillMode: Image.PreserveAspectCrop
            smooth: false; mipmap: false
            asynchronous: true
        }
        Image {  // no cover: a note
            x: 12 * d.k; y: 12 * d.k
            visible: !d.hasPlayer || d.art.length === 0
            width: 9 * d.k * 2; height: 9 * d.k * 2
            source: "file://" + d.share + "/bar/note.png"
            smooth: false
            opacity: 0.6
        }
        Column {
            x: 46 * d.k; y: 0
            width: (d.rw - 46) * d.k
            spacing: d.k
            Text {
                width: parent.width
                text: d.hasPlayer ? (d.title || "untitled") : "nothing playing"
                elide: Text.ElideRight
                color: d.hasPlayer ? d.text1 : d.text2
                font.family: d.fontFamily; font.pixelSize: Math.round(12 * d.fontScale); font.bold: d.fontBold
                renderType: Text.NativeRendering
            }
            Small {
                width: parent.width
                text: d.hasPlayer ? d.artist : "the graveyard is quiet"
                elide: Text.ElideRight
            }
        }
        // prev, play or pause, next: the bar's own little icons, twice as big.
        Row {
            x: 46 * d.k; y: 24 * d.k
            spacing: 4 * d.k
            visible: d.hasPlayer
            Repeater {
                model: [["prev", "previous"], [d.playing ? "pause" : "play", "playPause"], ["next", "next"]]
                Item {
                    required property var modelData
                    objectName: "music-" + modelData[1]
                    width: 16 * d.k; height: 16 * d.k
                    readonly property bool can: modelData[1] === "previous" ? d.canPrev : modelData[1] === "next" ? d.canNext : true
                    PixelFrame { k: d.k; steps: [1]; fill: b.hovered && parent.can ? "#24262d" : "#1b1b21"; edge: d.edge; lip: "transparent" }
                    Image {
                        anchors.centerIn: parent
                        width: 9 * d.k; height: 9 * d.k
                        source: "file://" + d.share + "/bar/" + parent.modelData[0] + ".png"
                        smooth: false
                        opacity: parent.can ? 1 : 0.35
                    }
                    HoverHandler { id: b }
                    TapHandler { onTapped: if (parent.can) d[parent.modelData[1]]() }
                }
            }
        }
        // Where it is in the track: an ember line, click or drag to move.
        Item {
            id: seekBar
            objectName: "seek"
            x: 0; y: 44 * d.k
            width: d.rw * d.k; height: 4 * d.k
            visible: d.hasPlayer && d.length > 0
            readonly property real frac: d.length > 0 ? Math.max(0, Math.min(1, d.position / d.length)) : 0
            Rectangle { y: d.k; width: parent.width; height: 2 * d.k; color: "#24262d" }
            Rectangle { y: d.k; width: Math.round(parent.width * parent.frac / d.k) * d.k; height: 2 * d.k; color: d.ember }
            Rectangle { x: Math.round(parent.width * parent.frac / d.k) * d.k - d.k; width: 2 * d.k; height: 4 * d.k; color: d.text1 }
            TapHandler {
                enabled: d.canSeek
                onTapped: (pt) => d.seek(d.length * Math.max(0, Math.min(1, pt.position.x / seekBar.width)))
            }
        }
        Small {
            anchors.right: parent.right
            y: 30 * d.k
            visible: d.hasPlayer && d.length > 0
            text: d.clock(d.position) + " / " + d.clock(d.length)
            font.pixelSize: Math.round(10 * d.fontScale)
        }
    }

    // -- the notifications --
    Item {
        id: past
        objectName: "notes"
        x: d.rx * d.k; y: (d.bodyY + 54) * d.k
        width: d.rw * d.k; height: (d.bodyH - 54) * d.k
        Rectangle { y: -3 * d.k; width: parent.width; height: d.k; color: "#1b1b21" }
        Small {
            height: 10 * d.k
            verticalAlignment: Text.AlignVCenter
            text: "notices" + (d.notes.length > 0 ? "  " + d.notes.length : "")
            font.bold: d.fontBold; font.letterSpacing: 1
        }
        Small {
            objectName: "clearAll"
            anchors.right: parent.right
            height: 10 * d.k
            verticalAlignment: Text.AlignVCenter
            visible: d.notes.length > 0
            text: "clear"
            color: c.hovered ? d.gold : d.text2
            HoverHandler { id: c }
            TapHandler { onTapped: d.allCleared() }
        }
        Small {
            y: 14 * d.k
            visible: d.notes.length === 0
            width: d.rw * d.k; wrapMode: Text.WordWrap
            text: "nothing new. he's been watching."
            color: "#5d534f"
        }
        ListView {
            id: list
            y: 11 * d.k
            width: parent.width; height: parent.height - 11 * d.k
            clip: true
            model: d.notes
            boundsBehavior: Flickable.StopAtBounds
            delegate: Item {
                required property var modelData
                required property int index
                width: list.width; height: 12 * d.k
                Rectangle { anchors.fill: parent; color: r.hovered ? "#1b1b21" : "transparent" }
                Rectangle {
                    x: 0; y: 4 * d.k; width: 2 * d.k; height: 4 * d.k
                    color: modelData.urgency >= 2 ? d.ember : modelData.urgency === 0 ? "#3a3a44" : "#bd8e59"
                }
                Text {
                    x: 5 * d.k
                    width: parent.width - 5 * d.k - 30 * d.k
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: (modelData.app ? modelData.app.toLowerCase() + "  " : "") + modelData.summary
                    elide: Text.ElideRight
                    color: d.text1
                    font.family: d.fontFamily; font.pixelSize: Math.round(11 * d.fontScale)
                    renderType: Text.NativeRendering
                }
                Small {
                    anchors.right: parent.right; anchors.rightMargin: d.k
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: Qt.formatDateTime(modelData.at, d.clock12 ? "h:mm AP" : "hh:mm")
                    font.pixelSize: Math.round(10 * d.fontScale)
                }
                HoverHandler { id: r }
                TapHandler { onTapped: d.noteCleared(index) }
            }
        }
    }

    // -- the vitals: four ember gauges across the bottom --
    Rectangle { x: d.pad * d.k; y: (d.bodyY + d.bodyH + 1) * d.k; width: (d.artW - 2 * d.pad) * d.k; height: d.k; color: "#1b1b21" }
    Row {
        objectName: "vitals"
        x: d.pad * d.k; y: (d.bodyY + d.bodyH + 5) * d.k
        spacing: 6 * d.k
        Repeater {
            model: [
                { name: "cpu", v: d.cpu, text: d.cpu >= 0 ? Math.round(d.cpu * 100) + "%" : "-" },
                { name: "mem", v: d.mem, text: d.memText || (d.mem >= 0 ? Math.round(d.mem * 100) + "%" : "-") },
                { name: "disk", v: d.disk, text: d.diskText || (d.disk >= 0 ? Math.round(d.disk * 100) + "%" : "-") },
                { name: "heat", v: d.temp >= 0 ? Math.min(1, Math.max(0, (d.temp - 30) / 65)) : -1, text: d.temp >= 0 ? Math.round(d.temp) + "\u00b0" : "-" }
            ]
            delegate: Item {
                id: g
                required property var modelData
                objectName: "vital-" + modelData.name
                width: ((d.artW - 2 * d.pad - 18) / 4) * d.k
                height: 9 * d.k
                readonly property int cells: 8
                readonly property int lit: modelData.v >= 0 ? Math.round(modelData.v * cells) : 0
                Small {
                    width: 14 * d.k; height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: g.modelData.name
                    font.pixelSize: Math.round(10 * d.tightScale)
                }
                Row {
                    x: 15 * d.k; y: 2 * d.k
                    spacing: d.k
                    Repeater {
                        model: g.cells
                        Rectangle {
                            required property int index
                            width: 2 * d.k; height: 5 * d.k
                            color: index >= g.lit ? "#24262d"
                                 : g.modelData.v >= 0.85 && index >= g.cells - 2 ? "#e8803f"
                                 : index >= 5 ? d.ember : "#8f3c29"
                        }
                    }
                }
                Small {
                    anchors.right: parent.right
                    height: parent.height
                    verticalAlignment: Text.AlignVCenter
                    text: g.modelData.text
                    color: g.modelData.v >= 0.85 ? "#e8803f" : d.text2
                    font.pixelSize: Math.round(10 * d.tightScale)
                }
            }
        }
    }
}
