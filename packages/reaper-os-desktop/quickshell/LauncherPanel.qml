// The app launcher's face: the reaper leans in, head tilted, while you type
// what you're looking for. A notched pixel frame two screen pixels to the art
// pixel, a search line with a block cursor, and up to eight matches; the one
// that Enter will open carries an ember. Start with > for actions (day,
// night, lock, power), start with / to find a file in your home folder,
// start with + to get an app from Arch's packages, - to remove one,
// or type a sum to have it worked out. It drops into
// place and dithers in as it opens (reveal 0 to 1), the ember slides between
// rows, and the frame grows and shrinks with the list. Pure QtQuick:
// Launcher.qml feeds it the installed apps and actions, so it can be
// previewed without Quickshell.
import QtQuick

FocusScope {
    id: panel
    // Fonts and text size from Look.qml, through the window that holds
    // this; plain monospace when it is shown on its own.
    property string fontFamily: "monospace"
    property real fontScale: 1
    property string titleFamily: fontFamily
    property real titleScale: fontScale
    // Pixel fonts have no bold, and a made-up one smears them.
    property bool fontBold: true
    property var apps: []              // [{ name, generic, keywords, icon }]
    property var actions: []           // [{ id, name, hint, keywords }]
    property var files: []             // [paths] found for the query after /, newest first
    property var packages: []          // ["name\tversion\tinstalled\twhat it is"] for the query after +
    property bool looking: false       // a + search is under way
    property string portraitDir: "/usr/share/reaper-os/notify"
    property bool animate: true
    property int maxShown: 8
    property alias query: input.text
    property int selected: 0
    property real reveal: 1            // 0 gone .. 1 open; Launcher.qml animates it
    signal launch(int index)           // index into apps
    signal act(string id)              // an action's id
    signal copy(string text)           // a worked-out sum, for the clipboard
    signal timer(int seconds, bool focus)   // "timer 25": turn the hourglass; "focus 50": for focus
    signal shot(int seconds)                // "screenshot 5": the whole screen in 5 seconds
    signal quiet(int seconds)               // "quiet 1h": notifications wait that long; "quiet": until turned off
    property string barDir: "/usr/share/reaper-os/bar"
    signal find(string words)          // "/thesis": look for files named like it
    signal openFile(string path)
    signal lookup(string words)        // "+gimp": look in Arch's packages
    signal getApp(string name)         // install one, in a terminal
    signal removeApp(int index)        // "-gimp": remove an installed app, in a terminal
    signal search(string words)        // nothing else fits: look it up on the web
    signal closed()

    // Screen pixels per art pixel: 2, or with fractional scaling the nearest
    // whole number of real pixels (3 at 125%), so every pixel stays even.
    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    readonly property real rowH: 13 * k

    // A sum, if the query is one: digits, + - * / % ^, brackets and dots only.
    function sum(q) {
        let e = q.trim()
        if (e.startsWith("=")) e = e.slice(1)
        if (!/^[\d\s.+\-*\/%^()]+$/.test(e) || !/\d/.test(e) || !/[+\-*\/%^]/.test(e.replace(/^\s*-/, ""))) return null
        try {
            const v = Function('"use strict"; return (' + e.replace(/\^/g, "**") + ")")()
            if (typeof v !== "number" || !isFinite(v)) return null
            return Number.isInteger(v) ? String(v) : String(Math.round(v * 1e10) / 1e10)
        } catch (_) { return null }
    }

    // A conversion, if the query is one: "5 ft in cm", "70 f to c", "2 kg in lb",
    // "3 cups in ml", "100 km/h in mph", "4 gib in gb". Worked out here, nothing sent.
    readonly property var units: [
        // [names], kind, how many of the base unit one is
        [["mm", "millimeter", "millimeters", "millimetre", "millimetres"], "length", 0.001],
        [["cm", "centimeter", "centimeters", "centimetre", "centimetres"], "length", 0.01],
        [["m", "meter", "meters", "metre", "metres"], "length", 1],
        [["km", "kilometer", "kilometers", "kilometre", "kilometres"], "length", 1000],
        [["in", "inch", "inches", "\""], "length", 0.0254],
        [["ft", "foot", "feet", "'"], "length", 0.3048],
        [["yd", "yard", "yards"], "length", 0.9144],
        [["mi", "mile", "miles"], "length", 1609.344],
        [["mg", "milligram", "milligrams"], "mass", 0.001],
        [["g", "gram", "grams"], "mass", 1],
        [["kg", "kilo", "kilos", "kilogram", "kilograms"], "mass", 1000],
        [["oz", "ounce", "ounces"], "mass", 28.349523125],
        [["lb", "lbs", "pound", "pounds"], "mass", 453.59237],
        [["st", "stone", "stones"], "mass", 6350.29318],
        [["ml", "milliliter", "milliliters", "millilitre", "millilitres"], "volume", 1],
        [["l", "liter", "liters", "litre", "litres"], "volume", 1000],
        [["tsp", "teaspoon", "teaspoons"], "volume", 4.92892159375],
        [["tbsp", "tablespoon", "tablespoons"], "volume", 14.78676478125],
        [["floz"], "volume", 29.5735295625],
        [["cup", "cups"], "volume", 236.5882365],
        [["pt", "pint", "pints"], "volume", 473.176473],
        [["gal", "gallon", "gallons"], "volume", 3785.411784],
        [["m/s"], "speed", 1],
        [["km/h", "kmh", "kph"], "speed", 1 / 3.6],
        [["mph"], "speed", 0.44704],
        [["knot", "knots", "kn"], "speed", 0.514444],
        [["s", "sec", "secs", "second", "seconds"], "time", 1],
        [["min", "mins", "minute", "minutes"], "time", 60],
        [["h", "hr", "hrs", "hour", "hours"], "time", 3600],
        [["day", "days"], "time", 86400],
        [["week", "weeks"], "time", 604800],
        [["byte", "bytes"], "data", 1],
        [["kb"], "data", 1e3], [["mb"], "data", 1e6], [["gb"], "data", 1e9], [["tb"], "data", 1e12],
        [["kib"], "data", 1024], [["mib"], "data", 1048576], [["gib"], "data", 1073741824], [["tib"], "data", 1099511627776],
        [["c", "°c", "celsius"], "temp", "c"], [["f", "°f", "fahrenheit"], "temp", "f"], [["k", "kelvin"], "temp", "k"]
    ]
    function unitOf(word) {
        const w = word.toLowerCase()
        for (const u of units) if (u[0].indexOf(w) >= 0) return u
        return null
    }
    function convert(q) {
        const m = /^\s*(-?\d+(?:\.\d+)?)\s*([a-z°\/'"]+)\s+(?:in|to|into)\s+([a-z°\/'"]+)\s*$/i.exec(q)
        if (!m) return null
        const a = unitOf(m[2]), b = unitOf(m[3])
        if (!a || !b || a[1] !== b[1]) return null
        const n = parseFloat(m[1])
        let v
        if (a[1] === "temp") {
            const c = a[2] === "c" ? n : a[2] === "f" ? (n - 32) * 5 / 9 : n - 273.15
            v = b[2] === "c" ? c : b[2] === "f" ? c * 9 / 5 + 32 : c + 273.15
        } else v = n * a[2] / b[2]
        if (!isFinite(v)) return null
        const shown = v !== 0 && Math.abs(v) < 0.01 ? String(Number(v.toPrecision(3))) : String(Math.round(v * 1e4) / 1e4)
        return { value: shown, name: "= " + shown + " " + m[3], hint: m[1] + " " + m[2] }
    }

    // A timer, if the query is one: "timer 25" (minutes), "timer 90s",
    // "timer 1.5h", "hourglass 10 min". Seconds, or -1.
    function timerOf(q) {
        if (/^focus$/i.test(q.trim())) return 25 * 60
        const m = /^(?:timer|hourglass|focus)\s+(\d+(?:\.\d+)?)\s*(s|secs?|seconds?|m|mins?|minutes?|h|hrs?|hours?)?$/i.exec(q.trim())
        if (!m) return -1
        const n = parseFloat(m[1]), u = (m[2] || "m").charAt(0).toLowerCase()
        const s = Math.round(n * (u === "s" ? 1 : u === "h" ? 3600 : 60))
        return s >= 1 && s <= 24 * 3600 ? s : -1
    }
    // Quiet notifications, if the query asks: "quiet", "quiet 45", "dnd 2h",
    // "do not disturb 90 min". Seconds (0: until you turn it off), or -1.
    function quietOf(q) {
        const m = /^(?:quiet|dnd|do not disturb)(?:\s+(?:for\s+)?(\d+(?:\.\d+)?)\s*(m|mins?|minutes?|h|hrs?|hours?)?)?$/i.exec(q.trim())
        if (!m) return -1
        if (m[1] === undefined) return 0
        const u = (m[2] || "m").charAt(0).toLowerCase()
        const s = Math.round(parseFloat(m[1]) * (u === "h" ? 3600 : 60))
        return s >= 60 && s <= 24 * 3600 ? s : -1
    }
    // A screenshot after a wait, if the query asks: "screenshot 5", "shot in 10s". Seconds, or -1.
    function shotOf(q) {
        const m = /^(?:screenshot|screen shot|shot)\s+(?:in\s+)?(\d+)\s*(?:s|secs?|seconds?)?$/i.exec(q.trim())
        if (!m) return -1
        const s = parseInt(m[1])
        return s >= 2 && s <= 60 ? s : -1
    }
    function spell(s) {
        if (s % 3600 === 0) return (s / 3600) + (s === 3600 ? " hour" : " hours")
        if (s % 60 === 0) return (s / 60) + (s === 60 ? " minute" : " minutes")
        if (s < 60) return s + (s === 1 ? " second" : " seconds")
        return Math.floor(s / 60) + " min " + (s % 60) + " s"
    }

    // What the list shows. A sum: its answer. A timer: the hourglass. ">": actions. Otherwise apps:
    // names that start with the query first, then names that contain it, then
    // the generic name and keywords. Empty query: every app, A to Z.
    readonly property var rows: {
        const raw = query
        const total = sum(raw)
        if (total !== null) return [{ kind: "sum", name: "= " + total, value: total }]
        const conv = convert(raw)
        if (conv) return [{ kind: "sum", name: conv.name, value: conv.value, hint: conv.hint }]
        const secs = timerOf(raw)
        if (secs > 0) {
            const focus = /^focus\b/i.test(raw.trim())
            return [{ kind: "timer", name: focus ? "Focus" : "Turn the hourglass",
                      hint: spell(secs) + (focus ? ", notifications wait" : ""), value: secs, focus: focus }]
        }
        const wait = shotOf(raw)
        if (wait > 0)
            return [{ kind: "shot", name: "Screenshot in " + spell(wait), value: wait, hint: "the whole screen, saved and copied" }]
        const hush = quietOf(raw)
        if (hush >= 0)
            return [{ kind: "quiet", name: "Quiet notifications", value: hush,
                      hint: hush > 0 ? "for " + spell(hush) + ", then they come back" : "until you turn it off" }]
        if (raw.startsWith("/")) {
            const home = files.length > 0 ? files[0].replace(/^(\/home\/[^\/]+|\/root)\/.*$/, "$1") : ""
            return files.slice(0, maxShown).map(p => {
                const cut = p.lastIndexOf("/")
                let dir = p.slice(0, cut)
                if (home && (dir === home || dir.startsWith(home + "/"))) dir = "~" + dir.slice(home.length)
                return { kind: "file", path: p, name: p.slice(cut + 1), hint: dir }
            })
        }
        if (raw.startsWith("+")) {
            if (raw.slice(1).trim().length < 2)
                return [{ kind: "get-help", name: "Get an app", hint: "type its name or what it does" }]
            if (packages.length > 0 && packages[0] === "#nolists")
                return [{ kind: "get-help", name: "Arch's package lists aren't here yet", hint: "> update fetches them" }]
            return packages.slice(0, maxShown).map(l => {
                const f = String(l).split("\t")
                const flat = f[4] === "flathub"
                return { kind: "get", pkg: f[0], name: flat ? (f[5] || f[0]) : f[0], installed: f[2] === "1",
                         hint: f[2] === "1" ? "installed" : (flat ? "Flathub: " : "") + (f[3] || "") }
            }).filter(r => /^[a-z0-9@_+][a-z0-9@._+-]{0,99}$/.test(r.pkg) || /^flathub:[A-Za-z0-9_-]+(\.[A-Za-z0-9_-]+){2,}$/.test(r.pkg))
        }
        if (raw.startsWith("-")) {
            const q = raw.slice(1).trim().toLowerCase()
            if (q.length === 0) return [{ kind: "remove-help", name: "Remove an app", hint: "type its name" }]
            const hits = []
            for (let i = 0; i < apps.length && hits.length < maxShown; i++)
                if ((apps[i].name || "").toLowerCase().indexOf(q) >= 0) hits.push({ kind: "remove", index: i, name: apps[i].name, icon: apps[i].icon || "", hint: "remove it" })
            return hits
        }
        if (raw.trim().startsWith(">")) {
            const q = raw.trim().slice(1).trim().toLowerCase()
            return actions.filter(a => q.length === 0 || a.name.toLowerCase().indexOf(q) >= 0
                                   || (a.keywords || []).some(w => String(w).indexOf(q) >= 0))
                          .slice(0, maxShown).map(a => ({ kind: "action", id: a.id, name: a.name, hint: a.hint || "" }))
        }
        const q = raw.trim().toLowerCase()
        const scored = []
        for (let i = 0; i < apps.length; i++) {
            const a = apps[i]
            const name = (a.name || "").toLowerCase()
            let score = -1
            if (q.length === 0) score = 0
            else if (name.startsWith(q)) score = 3
            else if (name.indexOf(q) >= 0) score = 2
            else if ((a.generic || "").toLowerCase().indexOf(q) >= 0
                     || (a.keywords || []).some(w => String(w).toLowerCase().indexOf(q) >= 0)) score = 1
            if (score >= 0) scored.push({ i: i, s: score, n: name })
        }
        scored.sort((x, y) => y.s - x.s || (x.n < y.n ? -1 : x.n > y.n ? 1 : 0))
        const found = scored.slice(0, maxShown).map(x => ({ kind: "app", index: x.i, name: apps[x.i].name, icon: apps[x.i].icon || "" }))
        // Not installed? Offer to look for it, then the web, last, for what
        // isn't on the computer.
        if (found.length === 0 && raw.trim().length >= 3)
            found.push({ kind: "look", name: "Look for it to install", hint: raw.trim(), words: raw.trim() })
        if (found.length < maxShown && raw.trim().length >= 2)
            found.push({ kind: "web", name: "Search the web", hint: raw.trim(), words: raw.trim() })
        return found
    }
    onQueryChanged: {
        selected = 0
        if (query.startsWith("/")) find(query.slice(1).trim())
        else if (query.startsWith("+")) lookup(query.slice(1).trim())
    }

    function move(d) {
        if (rows.length === 0) return
        selected = (selected + d + rows.length) % rows.length
    }
    function choose(r) {
        if (!r) return
        if (r.kind === "app") launch(r.index)
        else if (r.kind === "action" && r.id === "hourglass") { input.text = "timer "; input.cursorPosition = input.text.length }
        else if (r.kind === "action" && r.id === "get") { input.text = "+"; input.cursorPosition = 1 }
        else if (r.kind === "action" && r.id === "remove") { input.text = "-"; input.cursorPosition = 1 }
        else if (r.kind === "action") act(r.id)
        else if (r.kind === "sum") copy(r.value)
        else if (r.kind === "timer") timer(r.value, r.focus === true)
        else if (r.kind === "quiet") quiet(r.value)
        else if (r.kind === "shot") shot(r.value)
        else if (r.kind === "file") openFile(r.path)
        else if (r.kind === "web") search(r.words)
        else if (r.kind === "look") { input.text = "+" + r.words; input.cursorPosition = input.text.length }
        // One that's installed is looked for among the apps instead.
        else if (r.kind === "get" && r.installed) { input.text = r.name; input.cursorPosition = input.text.length }
        else if (r.kind === "get") getApp(r.pkg)
        else if (r.kind === "remove") removeApp(r.index)
    }
    function openSelected() {
        if (rows.length > 0) choose(rows[Math.min(selected, rows.length - 1)])
    }
    function reset() { input.text = ""; selected = 0; input.forceActiveFocus() }

    width: 200 * k
    readonly property real fullHeight: 4 * k + 28 * k + 6 * k + Math.max(1, rows.length) * rowH + 14 * k
    property real shownHeight: fullHeight
    Behavior on shownHeight { enabled: panel.animate; NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
    height: Math.round(shownHeight / k) * k
    clip: true

    // Opening: drop six art pixels into place while dithering in.
    transform: Translate { y: -Math.round((1 - panel.reveal) * 6) * panel.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: panel.reveal; cell: panel.k; axis: Qt.point(0, 0.6) }

    // The mouse only picks a row when it actually moves, so a list that
    // reflows under a resting pointer while you type keeps your selection.
    HoverHandler { id: pointer }
    readonly property point pointerAt: pointer.point.scenePosition
    property real pointerMovedAt: 0
    onPointerAtChanged: pointerMovedAt = Date.now()
    function pointerMoving() { return Date.now() - pointerMovedAt < 80 }

    // The scroll wheel (or two fingers) walks the list a row per notch.
    property real wheelAcc: 0
    WheelHandler {
        onWheel: event => {
            panel.wheelAcc += event.angleDelta.y
            while (panel.wheelAcc >= 120) { panel.move(-1); panel.wheelAcc -= 120 }
            while (panel.wheelAcc <= -120) { panel.move(1); panel.wheelAcc += 120 }
        }
    }

    // -- the frame, notched like the notifications --
    readonly property color ink: "#131217"
    readonly property color edge: "#5d534f"
    PixelFrame { k: panel.k; fill: panel.ink; edge: panel.edge }
    // Rust rim on the right edge, as on everything the moon doesn't light.
    Rectangle { x: parent.width - 2 * k; y: 3 * k; width: k; height: parent.height - 6 * k; color: "#5a2a20" }

    // -- the reaper, curious --
    Item {
        id: portrait
        x: 4 * k; y: 4 * k
        width: 32 * k; height: 28 * k
        clip: true
        property int frame: 0
        Image {
            source: "file://" + panel.portraitDir + "/portrait-curious.png"
            smooth: false
            width: sourceSize.width * panel.k
            height: sourceSize.height * panel.k
            x: -portrait.frame * 32 * panel.k
        }
        // He glances each time you type, then settles back.
        Timer { id: settle; interval: 420; onTriggered: portrait.frame = 0 }
        Connections {
            target: input
            function onTextChanged() { if (panel.animate) { portrait.frame = 1; settle.restart() } }
        }
        Rectangle { anchors.fill: parent; color: "transparent"; border.color: "#0b0a0d"; border.width: panel.k }
    }

    // -- the search line --
    Item {
        id: line
        x: portrait.x + portrait.width + 5 * k
        y: 4 * k
        width: panel.width - x - 5 * k
        height: 28 * k
        Text {
            y: 2 * panel.k
            text: "SEEK"
            color: "#87776d"
            font.family: panel.fontFamily; font.pixelSize: Math.round(10 * panel.fontScale); font.letterSpacing: 1
            renderType: Text.NativeRendering
        }
        Rectangle {   // the well the text sits in
            y: 10 * panel.k
            width: parent.width; height: 14 * panel.k
            color: "#0b0a0d"
            Rectangle { y: parent.height - panel.k; width: parent.width; height: panel.k; color: "#3b3533" }
        }
        TextInput {
            id: input
            x: 3 * panel.k
            y: 10 * panel.k + (14 * panel.k - height) / 2
            width: parent.width - 6 * panel.k
            focus: true
            color: "#ebcfb1"
            selectionColor: "#8f3c29"
            font.family: panel.fontFamily; font.pixelSize: Math.round(14 * panel.fontScale); font.bold: panel.fontBold
            renderType: Text.NativeRendering
            cursorDelegate: Rectangle {
                width: 2 * panel.k
                color: "#e8803f"
                property bool on: true
                visible: on
                Timer { running: panel.animate && panel.visible; repeat: true; interval: 530; onTriggered: parent.on = !parent.on }
            }
            Keys.onPressed: event => {
                const ctrl = event.modifiers & Qt.ControlModifier
                if (event.key === Qt.Key_Down || (event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier))
                    || (ctrl && (event.key === Qt.Key_N || event.key === Qt.Key_J))) { panel.move(1); event.accepted = true }
                else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab
                         || (ctrl && (event.key === Qt.Key_P || event.key === Qt.Key_K))) { panel.move(-1); event.accepted = true }
                else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_Home && ctrl) { panel.selected = 0; event.accepted = true }
                else if (event.key === Qt.Key_PageDown || event.key === Qt.Key_End && ctrl) { panel.selected = Math.max(0, panel.rows.length - 1); event.accepted = true }
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { panel.openSelected(); event.accepted = true }
                else if (event.key === Qt.Key_Escape) { panel.closed(); event.accepted = true }
            }
        }
        Text {
            x: input.x; y: input.y
            visible: input.text.length === 0
            text: "what are you looking for"
            color: "#514741"
            font: input.font
            renderType: Text.NativeRendering
        }
    }

    // -- the matches --
    // The highlight and its ember glide to the row Enter will open.
    property real selY: Math.min(selected, Math.max(0, rows.length - 1)) * rowH
    Behavior on selY { enabled: panel.animate; NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
    Item {
        visible: panel.rows.length > 0
        x: list.x
        y: list.y + Math.round(panel.selY / panel.k) * panel.k
        width: list.width; height: panel.rowH
        PixelFrame { k: panel.k; steps: [1]; fill: "#25262a"; edge: "#25262a"; lip: "transparent" }
        Rectangle { x: 2 * panel.k; y: 5 * panel.k; width: 2 * panel.k; height: 3 * panel.k; color: "#e8803f" }
        Rectangle { x: 2 * panel.k; y: 4 * panel.k; width: panel.k; height: panel.k; color: panel.emberHot ? "#f7e6cc" : "#f6b46a" }
    }
    // The ember's tip flickers while the launcher is open.
    property bool emberHot: false
    Timer { interval: 240; repeat: true; running: panel.animate && panel.visible; onTriggered: panel.emberHot = !panel.emberHot && Math.random() < 0.5 }

    Column {
        id: list
        x: 4 * k
        y: 4 * k + 28 * k + 6 * k
        width: panel.width - 8 * k
        Repeater {
            model: panel.rows
            Item {
                id: row
                required property var modelData
                required property int index
                readonly property var app: modelData
                readonly property bool current: index === panel.selected
                width: list.width
                height: panel.rowH
                Rectangle {
                    anchors.fill: parent
                    color: !row.current && hover.hovered ? "#181a20" : "transparent"
                }
                Image {
                    x: 7 * panel.k
                    y: (parent.height - height) / 2
                    width: 10 * panel.k; height: 10 * panel.k
                    sourceSize: Qt.size(width, height)
                    source: (row.app.kind === "app" || row.app.kind === "remove") && row.app.icon ? row.app.icon : ""
                    visible: status === Image.Ready
                    asynchronous: true
                }
                Text {
                    x: 20 * panel.k
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - 3 * panel.k
                    text: row.app.name + (row.app.hint ? "  <font color=\"#5d534f\">" + row.app.hint.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;") + "</font>" : "")
                    textFormat: row.app.hint ? Text.StyledText : Text.PlainText
                    color: row.app.kind === "sum" ? "#dcb57e" : row.current ? "#f7e6cc" : "#ab9a8c"
                    font.family: panel.fontFamily; font.pixelSize: Math.round(13 * panel.fontScale); font.bold: panel.fontBold && (row.current)
                    elide: Text.ElideRight
                    renderType: Text.NativeRendering
                }
                HoverHandler {
                    id: hover
                    onHoveredChanged: if (hovered && panel.pointerMoving()) panel.selected = row.index
                    onPointChanged: if (hovered && panel.pointerMoving()) panel.selected = row.index
                }
                TapHandler { onTapped: panel.choose(row.modelData) }
                // Actions and sums get a small glyph where an app has its icon,
                // a timer the hourglass, quiet the bell, a screenshot the frame.
                Image {
                    x: 8 * panel.k
                    anchors.verticalCenter: parent.verticalCenter
                    visible: row.app.kind === "timer" || row.app.kind === "quiet" || row.app.kind === "shot"
                    source: !visible ? "" : "file://" + panel.barDir + (row.app.kind === "shot" ? "/region.png" : row.app.kind === "quiet" ? "/bell.png" : row.app.focus ? "/focus-0.png" : "/hourglass-0.png")
                    // Each at its own pixel size: the frame 9 by 7, the bell 7 by 8, the hourglass 7 by 9.
                    readonly property size px: row.app.kind === "shot" ? Qt.size(9, 7) : row.app.kind === "quiet" ? Qt.size(7, 8) : Qt.size(7, 9)
                    width: px.width * panel.k; height: px.height * panel.k
                    sourceSize: px; smooth: false
                }
                Text {
                    x: 9 * panel.k
                    anchors.verticalCenter: parent.verticalCenter
                    visible: row.app.kind !== "app" && row.app.kind !== "remove" && row.app.kind !== "timer" && row.app.kind !== "quiet" && row.app.kind !== "shot"
                    text: row.app.kind === "sum" ? "=" : row.app.kind === "file" ? "/" : row.app.kind === "web" ? "?"
                        : (row.app.kind === "get" || row.app.kind === "look" || row.app.kind === "get-help") ? "+" : row.app.kind === "remove-help" ? "-" : ">"
                    color: "#c7582e"
                    font.family: panel.fontFamily; font.pixelSize: Math.round(13 * panel.fontScale); font.bold: panel.fontBold
                    renderType: Text.NativeRendering
                }
            }
        }
        Text {
            visible: panel.rows.length === 0
            height: panel.rowH
            x: 20 * panel.k
            verticalAlignment: Text.AlignVCenter
            text: panel.looking ? "looking..." : "nothing by that name"
            color: "#5d534f"
            font.family: panel.fontFamily; font.pixelSize: Math.round(12 * panel.fontScale)
            renderType: Text.NativeRendering
        }
    }

    // A quiet reminder of what else it does.
    Text {
        x: 6 * k
        y: panel.height - 11 * k
        visible: panel.height >= panel.fullHeight - panel.rowH
        width: panel.width - 12 * k; elide: Text.ElideRight
        text: ">  actions     /  files     +  apps     2+2  sums"
        color: "#514741"
        // Its own strip along the bottom: it grows with the text only so far.
        font.family: panel.fontFamily; font.pixelSize: Math.min(Math.round(10 * panel.fontScale), 6 * k); font.letterSpacing: 1
        renderType: Text.NativeRendering
    }
}
