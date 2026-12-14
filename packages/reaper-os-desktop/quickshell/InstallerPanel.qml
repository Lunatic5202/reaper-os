// The installer window's insides: the same questions as reaper-install, asked
// with the mouse in the desktop's look, the reaper beside them reacting.
//   the whole OS: disk, you, graphics (NVIDIA only), uses, language, place, ready
//   just the rice: which Arch install, ready
// then the work and the end. Tab or Enter goes on, Shift+Tab goes back.
// Pure QtQuick: Installer.qml feeds it what reaper-install probe found and
// runs what it asks for, so it can be previewed alone.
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
    // What reaper-install probe found; null while it looks.
    property var info: null
    property var zones: ["UTC"]
    // The work, from Installer.qml.
    property bool running: false
    property int phase: -1
    property int picks: 0
    property int picksTotal: 0
    property string lastLine: ""
    property int result: -1            // -1 not finished, 0 done, else what went wrong

    signal install(var answers, string password)
    signal installRice(string dev, string sub)
    signal wifi()
    signal classic()
    signal restart()
    signal showLog()
    signal recheck()
    signal closeRequested()
    signal retry()

    // Screen pixels per art pixel: 2, or with fractional scaling the nearest
    // whole number of real pixels (3 at 125%), so every pixel stays even.
    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    readonly property int artW: 360
    readonly property int artH: 214
    width: artW * k
    height: artH * k

    readonly property color ink: "#131217"
    readonly property color edge: "#5d534f"
    readonly property color text1: "#ebcfb1"
    readonly property color text2: "#87776d"
    readonly property color text3: "#6b5f59"
    readonly property color ember: "#c7582e"
    readonly property color ochre: "#bd8e59"
    readonly property color well: "#1f1d22"
    readonly property color seam: "#3b3533"

    // -- What's being asked ------------------------------------------------
    property string way: "whole"       // whole | rice
    property string page: "way"
    property int diskIndex: -1
    property int rootIndex: 0
    property string gpu: "nvidia"
    property var uses: ["everyday"]
    property int langIndex: 0
    property bool appsInLang: false
    property int keymapIndex: 0
    property string zone: "UTC"
    property string zoneFilter: ""
    property string username: ""
    property string password: ""
    property string password2: ""
    property string hostname: "reaper"
    property real hold: 0              // 0..1 while the install button is held
    property bool touched: false       // has the "you" page been left once

    readonly property var packs: [
        { id: "everyday", name: "Everyday", hint: "Firefox, LibreOffice, mpv, a file manager" },
        { id: "coding", name: "Coding", hint: "Code - OSS, Neovim, compilers, git, GitHub CLI, Node" },
        { id: "gaming", name: "Gaming", hint: "Steam with 32-bit drivers, GameMode, MangoHud" },
        { id: "creative", name: "Creative", hint: "GIMP, Krita, Inkscape, Blender, OBS, Audacity" },
        { id: "accessibility", name: "Accessibility", hint: "the Orca screen reader, on from the first login" },
        { id: "phone", name: "Phone", hint: "KDE Connect: your phone's notices, clipboard and files" }
    ]
    readonly property var langs: [
        ["English", "en_US"], ["Hindi", "hi_IN"], ["Bengali", "bn_IN"], ["Marathi", "mr_IN"],
        ["Tamil", "ta_IN"], ["Telugu", "te_IN"], ["Gujarati", "gu_IN"], ["Kannada", "kn_IN"],
        ["Malayalam", "ml_IN"], ["Punjabi", "pa_IN"], ["Urdu", "ur_IN"], ["Spanish", "es_ES"],
        ["French", "fr_FR"], ["German", "de_DE"], ["Portuguese (BR)", "pt_BR"], ["Russian", "ru_RU"],
        ["Arabic", "ar_EG"], ["Japanese", "ja_JP"], ["Chinese", "zh_CN"], ["Korean", "ko_KR"]
    ]
    // Console keymaps; the desktop follows the same layout.
    readonly property var keymaps: [
        ["English (US)", "us"], ["English (UK)", "uk"], ["German", "de-latin1"], ["French", "fr-latin1"],
        ["Spanish", "es"], ["Latin American", "la-latin1"], ["Portuguese (Brazil)", "br-abnt2"],
        ["Portuguese", "pt-latin1"], ["Italian", "it"], ["Swiss German", "de_CH-latin1"],
        ["Dutch", "nl"], ["Swedish", "sv-latin1"], ["Norwegian", "no-latin1"], ["Danish", "dk-latin1"],
        ["Finnish", "fi"], ["Polish", "pl"], ["Czech", "cz-qwertz"], ["Turkish", "trq"],
        ["Russian", "ru"], ["Ukrainian", "ua"], ["Japanese", "jp106"], ["Korean", "kr"]
    ]
    readonly property var zoneGuess: ({
        en_US: "", hi_IN: "Asia/Kolkata", bn_IN: "Asia/Kolkata", mr_IN: "Asia/Kolkata",
        ta_IN: "Asia/Kolkata", te_IN: "Asia/Kolkata", gu_IN: "Asia/Kolkata", kn_IN: "Asia/Kolkata",
        ml_IN: "Asia/Kolkata", pa_IN: "Asia/Kolkata", ur_IN: "Asia/Karachi", es_ES: "Europe/Madrid",
        fr_FR: "Europe/Paris", de_DE: "Europe/Berlin", pt_BR: "America/Sao_Paulo",
        ru_RU: "Europe/Moscow", ar_EG: "Africa/Cairo", ja_JP: "Asia/Tokyo", zh_CN: "Asia/Shanghai",
        ko_KR: "Asia/Seoul"
    })
    readonly property var keymapGuess: ({ de_DE: "de-latin1", fr_FR: "fr-latin1", es_ES: "es", pt_BR: "br-abnt2" })

    readonly property bool ready: info !== null
    readonly property bool online: ready && info.online
    readonly property var disks: ready ? info.disks : []
    readonly property var roots: ready ? info.roots : []
    readonly property bool nvidia: ready && info.nvidia
    readonly property var disk: diskIndex >= 0 && diskIndex < disks.length ? disks[diskIndex] : null
    readonly property real minBytes: 20 * 1024 * 1024 * 1024

    readonly property var wholePages: ["way", "disk", "you"].concat(nvidia ? ["graphics"] : [])
        .concat(["uses", "language", "place", "ready"])
    readonly property var ricePages: ["way", "rice", "ready"]
    readonly property var pages: page === "work" || page === "end" ? ["work", "end"]
        : (way === "rice" ? ricePages : wholePages)
    readonly property int pageNo: pages.indexOf(page)

    onInfoChanged: {
        if (!info) return
        if (info.accessibility && uses.indexOf("accessibility") < 0) uses = uses.concat(["accessibility"])
        const ds = info.disks || []
        if (diskIndex < 0 || diskIndex >= ds.length) {
            diskIndex = -1
            for (let i = 0; i < ds.length; ++i)
                if (ds[i].size >= minBytes && !ds[i].removable) { diskIndex = i; break }
        }
    }
    onLangIndexChanged: {
        const loc = langs[langIndex][1]
        if (zoneGuess[loc]) zone = zoneGuess[loc]
        const km = keymapGuess[loc] || "us"
        for (let i = 0; i < keymaps.length; ++i) if (keymaps[i][1] === km) keymapIndex = i
        if (loc === "en_US") appsInLang = false
    }
    onResultChanged: if (result >= 0) page = "end"
    // Keys go to the panel itself whenever no field is showing: a plain item
    // takes the focus, so a field that's gone doesn't keep it.
    onPageChanged: if (page !== "you" && page !== "place") keySink.forceActiveFocus()
    Item { id: keySink; focus: true }

    function bytes(n) {
        const gb = n / 1e9
        return gb >= 1000 ? (gb / 1000).toFixed(1) + " TB" : Math.round(gb) + " GB"
    }
    function diskName(d) {
        return (d.model || d.path.replace("/dev/", "")) + " · " + bytes(d.size)
    }
    function diskHint(d) {
        if (d.size < minBytes) return "too small; Reaper OS needs 20 GB or more"
        const how = (d.tran ? d.tran.toUpperCase() + " " : "") + (d.removable ? "removable " : "") + d.path
        return how + (d.has.length ? " · has " + d.has.slice(0, 3).join(", ") : " · empty")
    }
    function userError() {
        if (!username.length) return "Pick a user name."
        if (!/^[a-z_][a-z0-9_-]{0,31}$/.test(username)) return "User names are lower-case letters, digits, - and _."
        if (username === "root") return "root is taken; pick another."
        if (!password.length) return "Pick a password."
        if (password !== password2) return "The two passwords don't match."
        if (!/^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$/.test(hostname)) return "The computer name is letters, digits and - only."
        return ""
    }
    function canGo() {
        switch (page) {
        case "way": return ready && online && info.repo
        case "disk": return disk !== null && disk.size >= minBytes
        case "you": return userError() === ""
        case "rice": return roots.length > 0
        case "ready": return false
        default: return true
        }
    }
    function next() {
        if (page === "you") touched = true
        if (!canGo() || pageNo < 0 || pageNo >= pages.length - 1) return
        page = pages[pageNo + 1]
    }
    function back() {
        if (running || page === "work") return
        if (page === "end") { if (result !== 0) { page = "ready"; retry() } return }
        if (pageNo > 0) page = pages[pageNo - 1]
    }
    function toggleUse(id) {
        const i = uses.indexOf(id)
        uses = i < 0 ? uses.concat([id]) : uses.filter(u => u !== id)
    }
    function go() {
        hold = 0
        page = "work"
        if (way === "rice") {
            const r = roots[rootIndex]
            installRice(r.dev, r.sub)
            return
        }
        install({
            gpu: nvidia ? gpu : "", amd: !!info.amd, intel: !!info.intel, uses: uses,
            loc: langs[langIndex][1], ui: appsInLang, disk: disk.path, hostname: hostname,
            timezone: zone, keymap: keymaps[keymapIndex][1], username: username
        }, password)
        password = ""; password2 = ""
    }

    readonly property var stages: way === "rice"
        ? [[1, "Bring that system up to date"], [4, "Add the Reaper desktop"]]
        : [[0, "Prepare the disk"], [1, "Lay down the base system"], [2, "Set up the boot menu"],
           [3, "Make your account"], [4, "Add the Reaper desktop"], [5, "Add your picks"], [6, "Finish up"]]

    focus: true
    Keys.onPressed: event => {
        const key = event.key
        if (page === "ready" && (key === Qt.Key_Space || key === Qt.Key_Return || key === Qt.Key_Enter)) {
            if (!event.isAutoRepeat) holding.keyHeld = true
        } else if (key === Qt.Key_Tab || key === Qt.Key_Return || key === Qt.Key_Enter) next()
        else if (key === Qt.Key_Backtab) back()
        else if (key === Qt.Key_Escape) closeRequested()
        else return
        event.accepted = true
    }
    Keys.onReleased: event => {
        if (event.isAutoRepeat) return
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) holding.keyHeld = false
    }

    transform: Translate { y: -Math.round((1 - w.reveal) * 8) * w.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: w.reveal; cell: w.k; axis: Qt.point(0.5, 0.8) }

    // The frame, as the other panels draw it.
    PixelFrame { k: w.k; fill: w.ink; edge: w.edge }
    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds }

    // He watches: glad, curious about your disks, wary when something will be
    // erased, busy while it installs, worried if it failed.
    ReaperSprite {
        x: 6 * w.k; y: (w.artH - 60 - 12) * w.k
        k: w.k
        dir: w.share + "/companion"
        meta: w.reaperMeta
        playing: w.animate
        mood: !w.ready ? "curious"
            : (w.page === "way" && !w.online) ? "concerned"
            : w.page === "way" ? "excited"
            : w.page === "ready" ? (w.hold > 0 ? "alert" : "concerned")
            : w.page === "work" ? "working"
            : w.page === "end" ? (w.result === 0 ? "excited" : "concerned")
            : w.page === "you" ? "idle" : "curious"
    }
    Rectangle { x: 4 * w.k; y: (w.artH - 14) * w.k; width: 76 * w.k; height: w.k; color: "#2f3641" }

    readonly property int tx: 86
    readonly property int tw: artW - tx - 8

    component Label: Text {
        color: w.text2
        font.family: w.fontFamily; font.pixelSize: Math.round(13 * w.fontScale)
        renderType: Text.NativeRendering
        wrapMode: Text.WordWrap
    }

    Text {
        x: w.tx * w.k; y: 9 * w.k
        width: w.tw * w.k
        elide: Text.ElideRight
        text: ({
            way: !w.ready ? "Looking at this computer..." : "Install Reaper OS",
            disk: "Which disk?", you: "Who are you?", graphics: "Which NVIDIA driver?",
            uses: "What will you use it for?", language: "Which language?",
            place: "Keyboard and time zone", rice: "Which Arch install?",
            ready: w.way === "rice" ? "Ready to add the rice" : "Ready to install",
            work: w.way === "rice" ? "Adding the rice" : "Installing",
            end: w.result === 0 ? "He has a new home." : "That didn't work."
        })[w.page] || ""
        color: w.text1
        font.family: w.titleFamily; font.pixelSize: Math.round(18 * w.titleScale); font.bold: w.fontBold && (w.titleFamily === w.fontFamily)
        renderType: Text.NativeRendering
    }

    // A choice row: an ember marks the one that's set.
    component Choice: Item {
        id: c
        property string name
        property string hint
        property bool current
        property bool usable: true
        property bool box: false       // a tick box rather than one-of-many
        property int rows: 22
        signal picked()
        width: w.tw * w.k
        height: rows * w.k
        opacity: usable ? 1 : 0.45
        PixelFrame { k: w.k; steps: [2, 1]; fill: c.current ? w.well : (hov.hovered && c.usable ? "#18171c" : "transparent"); edge: c.current ? w.seam : fill; lip: "transparent" }
        Rectangle {
            x: 4 * w.k; y: (c.height - (c.box ? 5 : 3) * w.k) / 2
            width: (c.box ? 5 : 3) * w.k; height: width
            color: c.current ? w.ember : (c.box ? "transparent" : w.seam)
            border.width: c.box ? w.k : 0; border.color: c.current ? w.ember : w.seam
        }
        Text {
            x: 13 * w.k; y: (c.hint ? 3 : (c.rows - 8) / 2) * w.k
            width: parent.width - 16 * w.k; elide: Text.ElideRight
            text: c.name
            color: c.current ? w.text1 : w.text2
            font.family: w.fontFamily; font.pixelSize: Math.round(14 * w.fontScale); font.bold: w.fontBold && (c.current)
            renderType: Text.NativeRendering
        }
        Text {
            x: 13 * w.k; y: 12 * w.k
            width: parent.width - 16 * w.k; elide: Text.ElideRight
            visible: c.hint.length > 0
            text: c.hint
            color: w.text3
            font.family: w.fontFamily; font.pixelSize: Math.round(11 * w.fontScale)
            renderType: Text.NativeRendering
        }
        HoverHandler { id: hov; cursorShape: c.usable ? Qt.PointingHandCursor : Qt.ArrowCursor }
        TapHandler { enabled: c.usable; onTapped: c.picked() }
    }

    // A field: a label above a sunken line you type into.
    component Field: Item {
        id: f
        property string label
        property alias text: input.text
        property bool secret: false
        property Item nextField: null
        property Item prevField: null
        property bool takeFocus: false
        readonly property alias input: input
        signal edited(string text)
        onTakeFocusChanged: if (takeFocus) Qt.callLater(() => input.forceActiveFocus())
        width: (w.tw / 2 - 3) * w.k
        height: 24 * w.k
        Text {
            text: f.label
            color: w.text3
            font.family: w.fontFamily; font.pixelSize: Math.round(11 * w.fontScale)
            renderType: Text.NativeRendering
        }
        Rectangle {
            y: 9 * w.k; width: parent.width; height: 14 * w.k
            color: "transparent"
            PixelFrame { k: w.k; steps: [2, 1]; fill: w.well; edge: input.activeFocus ? "#8f3c29" : w.seam; lip: "transparent" }
            TextInput {
                id: input
                x: 4 * w.k; y: (parent.height - height) / 2
                width: parent.width - 8 * w.k
                clip: true
                color: w.text1
                selectionColor: "#8f3c29"
                echoMode: f.secret ? TextInput.Password : TextInput.Normal
                passwordCharacter: "*"
                font.family: w.fontFamily; font.pixelSize: Math.round(14 * w.fontScale); font.bold: w.fontBold
                renderType: Text.NativeRendering
                cursorDelegate: Rectangle { width: 2 * w.k; color: "#e8803f"; visible: input.activeFocus }
                Keys.onTabPressed: event => {
                    if (f.nextField) { f.nextField.forceActiveFocus(); event.accepted = true }
                    else event.accepted = false
                }
                Keys.onBacktabPressed: event => {
                    if (f.prevField) { f.prevField.forceActiveFocus(); event.accepted = true }
                    else event.accepted = false
                }
                onTextChanged: f.edited(text)
            }
            TapHandler { onTapped: input.forceActiveFocus() }
        }
    }

    readonly property int cy: 24       // where page content starts, in art pixels

    // -- way ---------------------------------------------------------------
    Column {
        x: w.tx * w.k; y: w.cy * w.k
        spacing: 2 * w.k
        visible: w.page === "way"
        Label {
            width: w.tw * w.k
            visible: !w.ready
            text: "Finding your disks, graphics and network."
        }
        Choice {
            visible: w.ready
            name: "The whole OS"; hint: "Reaper OS on a disk of its own"
            current: w.way === "whole"
            onPicked: w.way = "whole"
        }
        Choice {
            visible: w.ready
            name: "Just the rice"; hint: "the Reaper desktop on an Arch install already here"
            current: w.way === "rice"
            onPicked: w.way = "rice"
        }
        Item { width: 1; height: 4 * w.k; visible: w.ready }
        Label {
            width: w.tw * w.k
            visible: w.ready && !w.online
            color: w.ochre
            text: "You're not online yet. The install downloads from the Arch mirrors."
        }
        Row {
            spacing: 10 * w.k
            visible: w.ready && !w.online
            LinkText { text: "connect to Wi-Fi"; onClicked: w.wifi() }
            LinkText { text: "check again"; onClicked: w.recheck() }
        }
        Label {
            width: w.tw * w.k
            visible: w.ready && w.online && !w.info.repo
            color: w.ochre
            text: "This USB was made without the Reaper packages, so it can't install."
        }
        Label {
            width: w.tw * w.k
            visible: w.ready && w.online && w.info.repo
            text: "Nothing is written until the last step, and you'll see what happens first."
        }
    }

    component LinkText: Text {
        id: lt
        signal clicked()
        color: lh.hovered ? w.text1 : w.ochre
        font.family: w.fontFamily; font.pixelSize: Math.round(12 * w.fontScale); font.underline: lh.hovered
        renderType: Text.NativeRendering
        HoverHandler { id: lh; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: lt.clicked() }
    }

    // -- disk --------------------------------------------------------------
    Column {
        x: w.tx * w.k; y: w.cy * w.k
        spacing: 2 * w.k
        visible: w.page === "disk"
        Label {
            width: w.tw * w.k
            visible: w.disks.length === 0
            text: "No disk to install onto. A disk in use or the USB itself isn't offered."
        }
        Repeater {
            model: w.page === "disk" ? w.disks.slice(0, 5) : []
            Choice {
                required property var modelData
                required property int index
                name: w.diskName(modelData); hint: w.diskHint(modelData)
                current: index === w.diskIndex
                usable: modelData.size >= w.minBytes
                onPicked: w.diskIndex = index
            }
        }
        Item { width: 1; height: 2 * w.k }
        Label {
            width: w.tw * w.k
            visible: w.disk !== null
            color: w.ochre
            text: w.disk ? "Everything on " + w.disk.path + " will be erased." : ""
        }
        LinkText {
            text: "keep other systems or split the disk myself"
            onClicked: w.classic()
        }
    }

    // -- you ---------------------------------------------------------------
    Item {
        x: w.tx * w.k; y: w.cy * w.k
        width: w.tw * w.k; height: 90 * w.k
        visible: w.page === "you"
        Field {
            id: fUser
            label: "your user name"
            text: w.username
            onEdited: t => w.username = t
            takeFocus: w.page === "you"
            nextField: fHost.input
        }
        Field {
            id: fHost
            x: (w.tw / 2 + 3) * w.k
            label: "this computer's name"
            text: w.hostname
            onEdited: t => w.hostname = t
            nextField: fPass.input
            prevField: fUser.input
        }
        Field {
            id: fPass
            y: 27 * w.k
            label: "a password"
            secret: true
            text: w.password
            onEdited: t => w.password = t
            nextField: fPass2.input
            prevField: fHost.input
        }
        Field {
            id: fPass2
            x: (w.tw / 2 + 3) * w.k; y: 27 * w.k
            label: "the password again"
            secret: true
            text: w.password2
            onEdited: t => w.password2 = t
            prevField: fPass.input
        }
        Label {
            y: 56 * w.k
            width: w.tw * w.k
            readonly property string err: w.userError()
            color: err && (w.touched || w.password2.length) ? w.ochre : w.text3
            text: err && (w.touched || w.password2.length) ? err
                : "The password is for logging in and for admin tasks (sudo)."
                  + (w.password.length > 0 && w.password.length < 6 ? " It's short, so easy to guess." : "")
        }
    }

    // -- graphics ----------------------------------------------------------
    Column {
        x: w.tx * w.k; y: w.cy * w.k
        spacing: 2 * w.k
        visible: w.page === "graphics"
        Choice {
            name: "NVIDIA's own"; hint: "RTX cards and GTX 16 series or newer; best for games"
            current: w.gpu === "nvidia"
            onPicked: w.gpu = "nvidia"
        }
        Choice {
            name: "Open-source"; hint: "older cards, GTX 10 series and before"
            current: w.gpu === "nouveau"
            onPicked: w.gpu = "nouveau"
        }
        Item { width: 1; height: 2 * w.k }
        Repeater {
            model: w.ready ? w.info.gpus.slice(0, 3) : []
            Text {
                required property var modelData
                width: w.tw * w.k; elide: Text.ElideRight
                text: modelData.replace(/ \[[0-9a-f]{4}:[0-9a-f]{4}\]/g, "").replace(/ \(rev [0-9a-f]+\)/, "")
                color: w.text3
                font.family: w.fontFamily; font.pixelSize: Math.round(11 * w.fontScale)
                renderType: Text.NativeRendering
            }
        }
    }

    // -- uses --------------------------------------------------------------
    Column {
        x: w.tx * w.k; y: (w.cy - 1) * w.k
        spacing: w.k
        visible: w.page === "uses"
        Repeater {
            model: w.packs
            Choice {
                required property var modelData
                box: true; rows: 21
                name: modelData.name; hint: modelData.hint
                current: w.uses.indexOf(modelData.id) >= 0
                onPicked: w.toggleUse(modelData.id)
            }
        }
        Label {
            width: w.tw * w.k
            color: w.text3; font.pixelSize: Math.round(11 * w.fontScale)
            text: w.uses.length ? "They download during the install, not from this USB." : "Just the desktop, then."
        }
    }

    // -- language ----------------------------------------------------------
    Item {
        x: w.tx * w.k; y: w.cy * w.k
        width: w.tw * w.k; height: 150 * w.k
        visible: w.page === "language"
        Grid {
            columns: 4
            columnSpacing: 2 * w.k; rowSpacing: 2 * w.k
            Repeater {
                model: w.langs
                Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool on: index === w.langIndex
                    width: (w.tw / 4 - 2) * w.k; height: 13 * w.k
                    color: "transparent"
                    PixelFrame { k: w.k; steps: [2, 1]; fill: parent.on ? w.well : (lh2.hovered ? "#18171c" : "transparent"); edge: parent.on ? w.seam : fill; lip: "transparent" }
                    Rectangle { x: 3 * w.k; y: 5 * w.k; width: 3 * w.k; height: 3 * w.k; color: parent.on ? w.ember : w.seam }
                    Text {
                        x: 9 * w.k; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 10 * w.k; elide: Text.ElideRight
                        text: modelData[0]
                        color: parent.on ? w.text1 : w.text2
                        font.family: w.fontFamily; font.pixelSize: Math.round(12 * w.fontScale); font.bold: w.fontBold && (parent.on)
                        renderType: Text.NativeRendering
                    }
                    HoverHandler { id: lh2; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: w.langIndex = index }
                }
            }
        }
        Choice {
            y: 76 * w.k
            box: true; rows: 20
            usable: w.langIndex > 0
            name: "Show apps like Firefox in " + w.langs[w.langIndex][0] + " too"
            hint: "its fonts and a way to type it come either way"
            current: w.appsInLang
            onPicked: w.appsInLang = !w.appsInLang
        }
        Label {
            y: 99 * w.k
            width: w.tw * w.k
            color: w.text3; font.pixelSize: Math.round(11 * w.fontScale)
            text: "Reaper's own screens stay in English for now."
        }
    }

    // -- place: keyboard and time zone --------------------------------------
    Item {
        id: placeItem
        x: w.tx * w.k; y: w.cy * w.k
        width: w.tw * w.k; height: 150 * w.k
        visible: w.page === "place"
        Text {
            text: "keyboard"
            color: w.text3
            font.family: w.fontFamily; font.pixelSize: Math.round(11 * w.fontScale)
            renderType: Text.NativeRendering
        }
        Stepper {
            y: 9 * w.k
            text: w.keymaps[w.keymapIndex][0]
            onStep: d => w.keymapIndex = (w.keymapIndex + d + w.keymaps.length) % w.keymaps.length
        }
        Field {
            id: zf
            y: 30 * w.k
            width: w.tw * w.k
            label: "time zone: type a city to find it"
            onEdited: t => w.zoneFilter = t
            takeFocus: w.page === "place"
        }
        readonly property var found: {
            const q = w.zoneFilter.trim().toLowerCase().replace(/ /g, "_")
            if (!q) return []
            return w.zones.filter(z => z.toLowerCase().indexOf(q) >= 0).slice(0, 4)
        }
        Column {
            y: 56 * w.k
            spacing: w.k
            Repeater {
                model: placeItem.found
                Choice {
                    required property var modelData
                    rows: 12
                    name: modelData.replace(/_/g, " ")
                    current: modelData === w.zone
                    onPicked: w.zone = modelData
                }
            }
        }
        Text {
            y: 110 * w.k
            width: w.tw * w.k; elide: Text.ElideRight
            text: "set to " + w.zone.replace(/_/g, " ")
            color: w.ochre
            font.family: w.fontFamily; font.pixelSize: Math.round(13 * w.fontScale); font.bold: w.fontBold
            renderType: Text.NativeRendering
        }
    }

    component Stepper: Item {
        id: st
        property string text
        signal step(int d)
        width: w.tw * w.k; height: 14 * w.k
        PixelFrame { k: w.k; steps: [2, 1]; fill: w.well; edge: w.seam; lip: "transparent" }
        Text {
            x: 4 * w.k; anchors.verticalCenter: parent.verticalCenter
            text: "<"; color: sl.hovered ? w.text1 : w.ochre
            font.family: w.fontFamily; font.pixelSize: Math.round(14 * w.fontScale); font.bold: w.fontBold
            renderType: Text.NativeRendering
            HoverHandler { id: sl; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: st.step(-1) }
        }
        Text {
            anchors.centerIn: parent
            text: st.text; color: w.text1
            font.family: w.fontFamily; font.pixelSize: Math.round(14 * w.fontScale); font.bold: w.fontBold
            renderType: Text.NativeRendering
        }
        Text {
            anchors.right: parent.right; anchors.rightMargin: 4 * w.k
            anchors.verticalCenter: parent.verticalCenter
            text: ">"; color: sr.hovered ? w.text1 : w.ochre
            font.family: w.fontFamily; font.pixelSize: Math.round(14 * w.fontScale); font.bold: w.fontBold
            renderType: Text.NativeRendering
            HoverHandler { id: sr; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: st.step(1) }
        }
    }

    // -- rice --------------------------------------------------------------
    Column {
        x: w.tx * w.k; y: w.cy * w.k
        spacing: 2 * w.k
        visible: w.page === "rice"
        Label {
            width: w.tw * w.k
            visible: w.roots.length === 0
            text: "No Arch install found on this computer's disks. An encrypted one shows up here once it's open."
        }
        Repeater {
            model: w.page === "rice" ? w.roots.slice(0, 4) : []
            Choice {
                required property var modelData
                required property int index
                name: modelData.dev + (modelData.sub ? " (" + modelData.sub + ")" : "")
                hint: modelData.size + " · its files and desktop stay as they are"
                current: index === w.rootIndex
                onPicked: w.rootIndex = index
            }
        }
        Label {
            width: w.tw * w.k
            visible: w.roots.length > 0
            color: w.text3; font.pixelSize: Math.round(11 * w.fontScale)
            text: "It's brought up to date first, as Arch needs, then gets a Reaper OS session at its login screen."
        }
    }

    // -- ready -------------------------------------------------------------
    Column {
        x: w.tx * w.k; y: w.cy * w.k
        spacing: w.k
        visible: w.page === "ready"
        Repeater {
            model: w.page !== "ready" ? [] : w.way === "rice"
                ? [["into", w.roots.length ? w.roots[w.rootIndex].dev : ""],
                   ["adds", "the Reaper desktop and its companion"]]
                : [["disk", w.disk ? w.diskName(w.disk) + ", erased" : ""],
                   ["you", w.username + " on " + w.hostname],
                   ["graphics", (w.nvidia ? (w.gpu === "nvidia" ? "NVIDIA's own" : "open-source NVIDIA") : "")
                        + (w.info && w.info.amd ? (w.nvidia ? ", " : "") + "AMD" : "")
                        + (w.info && w.info.intel ? (w.nvidia || w.info.amd ? ", " : "") + "Intel" : "") || "open-source"],
                   ["for", w.uses.length ? w.uses.join(", ") : "just the desktop"],
                   ["language", w.langs[w.langIndex][0] + (w.appsInLang ? ", apps too" : "")],
                   ["keyboard", w.keymaps[w.keymapIndex][0]],
                   ["time", w.zone.replace(/_/g, " ")]]
            Row {
                required property var modelData
                spacing: 4 * w.k
                Text {
                    width: 34 * w.k
                    text: modelData[0]
                    color: w.text3
                    font.family: w.fontFamily; font.pixelSize: Math.round(12 * w.fontScale)
                    renderType: Text.NativeRendering
                }
                Text {
                    width: (w.tw - 38) * w.k; elide: Text.ElideRight
                    text: modelData[1]
                    color: modelData[0] === "disk" ? w.ochre : w.text1
                    font.family: w.fontFamily; font.pixelSize: Math.round(13 * w.fontScale)
                    renderType: Text.NativeRendering
                }
            }
        }
    }

    // Hold to go: a slow ember fill, so nobody erases a disk by accident.
    Item {
        id: holding
        property bool keyHeld: false
        readonly property bool held: holdTap.pressed || keyHeld
        visible: w.page === "ready"
        x: w.tx * w.k; y: (w.artH - 46) * w.k
        width: w.tw * w.k; height: 16 * w.k
        PixelFrame { k: w.k; steps: [2, 1]; fill: w.well; edge: holding.held ? w.ember : w.seam; lip: "transparent" }
        Rectangle {
            x: w.k; y: w.k; height: parent.height - 2 * w.k
            width: Math.round((parent.width - 2 * w.k) * w.hold / w.k) * w.k
            color: "#8f3c29"
        }
        Text {
            anchors.centerIn: parent
            text: w.hold > 0 ? "keep holding..." : (w.way === "rice" ? "hold to add the rice" : "hold to erase " + (w.disk ? w.disk.path : "") + " and install")
            color: w.text1
            font.family: w.fontFamily; font.pixelSize: Math.round(13 * w.fontScale); font.bold: w.fontBold
            renderType: Text.NativeRendering
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { id: holdTap; longPressThreshold: 10 }
        Timer {
            interval: 40; repeat: true
            running: w.page === "ready" && (holding.held || w.hold > 0)
            onTriggered: {
                if (holding.held) w.hold = Math.min(1, w.hold + 0.025)
                else w.hold = Math.max(0, w.hold - 0.08)
                if (w.hold >= 1) w.go()
            }
        }
    }
    Text {
        visible: w.page === "ready"
        x: w.tx * w.k; y: (w.artH - 28) * w.k
        text: "press and hold, or hold Enter"
        color: w.text3
        font.family: w.fontFamily; font.pixelSize: Math.round(11 * w.fontScale)
        renderType: Text.NativeRendering
    }

    // -- work --------------------------------------------------------------
    Column {
        x: w.tx * w.k; y: w.cy * w.k
        spacing: w.k
        visible: w.page === "work" || (w.page === "end" && w.result !== 0)
        Repeater {
            model: w.stages
            Row {
                required property var modelData
                required property int index
                readonly property int n: modelData[0]
                readonly property bool done: w.phase > n || (w.result === 0)
                readonly property bool now: w.phase === n && w.result < 0
                readonly property bool failed: w.result > 0 && (w.phase === n || (w.phase < 0 && index === 0))
                spacing: 5 * w.k
                height: 11 * w.k
                Rectangle {
                    y: 3 * w.k
                    width: 4 * w.k; height: 4 * w.k
                    color: parent.failed ? w.ember : parent.done ? w.ochre : parent.now ? (blink.on ? w.ember : "#8f3c29") : w.seam
                }
                Text {
                    text: modelData[1] + (parent.now && n === 5 && w.picksTotal > 0 ? "  " + w.picks + " of " + w.picksTotal : "")
                    color: parent.now || parent.failed ? w.text1 : parent.done ? w.text2 : w.text3
                    font.family: w.fontFamily; font.pixelSize: Math.round(13 * w.fontScale); font.bold: w.fontBold && (parent.now)
                    renderType: Text.NativeRendering
                }
            }
        }
    }
    Timer { id: blink; property bool on: true; interval: 450; repeat: true; running: w.page === "work" && w.animate; onTriggered: on = !on }

    // A thin bar of how far along, in whole pixels, and the last thing it said.
    Item {
        visible: w.page === "work"
        x: w.tx * w.k; y: (w.artH - 40) * w.k
        width: w.tw * w.k; height: 22 * w.k
        readonly property real frac: {
            const s = w.stages
            let i = 0
            for (; i < s.length; ++i) if (s[i][0] >= w.phase) break
            let f = (i + (s[i] && s[i][0] === w.phase ? 0.5 : 0)) / s.length
            if (w.phase === 5 && w.picksTotal > 0) f = (5 + w.picks / w.picksTotal) / s.length
            return Math.max(0.02, Math.min(1, f))
        }
        Rectangle { width: parent.width; height: 4 * w.k; color: w.well }
        Rectangle { width: Math.round(parent.width * parent.frac / (2 * w.k)) * 2 * w.k; height: 4 * w.k; color: w.ember }
        Text {
            y: 8 * w.k
            width: parent.width; elide: Text.ElideRight
            text: w.lastLine
            color: w.text3
            font.family: w.fontFamily; font.pixelSize: Math.round(11 * w.fontScale)
            renderType: Text.NativeRendering
        }
    }

    // -- end ---------------------------------------------------------------
    Label {
        x: w.tx * w.k; y: w.cy * w.k
        width: w.tw * w.k
        visible: w.page === "end" && w.result === 0
        lineHeight: 1.15
        text: w.way === "rice"
            ? "The Reaper desktop is in that system now. Restart into it, log in, and pick Reaper OS at its login screen."
            : "Reaper OS is on " + (w.disk ? w.disk.path : "the disk") + ". Take the USB out, restart, and log in as "
              + w.username + ".\n\nHe'll be waiting on the hill."
    }
    Label {
        x: w.tx * w.k; y: (w.artH - 58) * w.k
        width: w.tw * w.k
        visible: w.page === "end" && w.result > 0
        color: w.ochre
        text: w.lastLine ? "It stopped at: " + w.lastLine : "It stopped before it started."
        maximumLineCount: 2; elide: Text.ElideRight
    }

    // -- the way on ----------------------------------------------------------
    Row {
        x: w.tx * w.k; y: (w.artH - 12) * w.k
        spacing: 3 * w.k
        visible: w.page !== "work" && w.page !== "end"
        Repeater {
            model: w.pages.length - 0
            Rectangle {
                required property int index
                width: 3 * w.k; height: (index === w.pageNo ? 5 : 3) * w.k
                y: (index === w.pageNo ? 0 : 2) * w.k
                color: index === w.pageNo ? w.ember : index < w.pageNo ? w.ochre : w.seam
            }
        }
    }
    Text {
        id: go
        objectName: "installerNext"
        anchors.right: parent.right; anchors.rightMargin: 8 * w.k
        y: (w.artH - 14) * w.k
        visible: w.page !== "ready" && w.page !== "work"
        readonly property bool ok: w.page === "end" || w.canGo()
        text: w.page === "end" ? (w.result === 0 ? "restart  >" : "show the log  >") : "next  >"
        color: !ok ? w.seam : (w.page === "end" && w.result === 0 ? w.ember : (gh.hovered ? w.ember : w.text1))
        font.family: w.fontFamily; font.pixelSize: Math.round(14 * w.fontScale); font.bold: w.fontBold
        renderType: Text.NativeRendering
        HoverHandler { id: gh; cursorShape: go.ok ? Qt.PointingHandCursor : Qt.ArrowCursor }
        TapHandler {
            onTapped: {
                if (w.page === "end") { if (w.result === 0) w.restart(); else w.showLog() }
                else w.next()
            }
        }
    }
    Text {
        anchors.right: go.visible ? go.left : parent.right
        anchors.rightMargin: (go.visible ? 14 : 8) * w.k
        y: (w.artH - 14) * w.k
        visible: w.page !== "work" && !(w.page === "end" && w.result === 0) && (w.pageNo > 0 || w.page === "end")
        text: w.page === "end" ? "<  try again" : "<  back"
        color: bh.hovered ? w.text1 : w.text3
        font.family: w.fontFamily; font.pixelSize: Math.round(13 * w.fontScale)
        renderType: Text.NativeRendering
        HoverHandler { id: bh; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: w.back() }
    }
    Text {
        anchors.right: parent.right; anchors.rightMargin: 6 * w.k
        y: 6 * w.k
        text: w.running ? "esc  hide" : "esc"
        color: xh.hovered ? w.text1 : w.text3
        font.family: w.fontFamily; font.pixelSize: Math.round(11 * w.fontScale)
        renderType: Text.NativeRendering
        HoverHandler { id: xh; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: w.closeRequested() }
    }
}
