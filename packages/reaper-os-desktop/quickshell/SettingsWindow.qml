// The Settings window: Super+comma, "> settings" in the launcher, a right
// click on Wi-Fi or Bluetooth in quick settings, or
// `qs ipc call settingswindow open wifi|bluetooth|screens|sound|mouse|keyboard|power|time|about`.
// It shows SettingsPanel and does what it asks through reaper-settings and
// Hyprland. Nothing is read while it's closed; while it's open the page in
// view is read again every 4 seconds (Wi-Fi and Bluetooth), but not while you
// type a password or something is running.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire

Scope {
    id: root
    property bool open: false
    property bool loaded: false
    property string page: "wifi"
    property var after: null           // run once when it closes (the installer comes back)

    property string wifiRadio: "none"
    property var nets: []
    property bool wifiLooking: false
    property string btPower: "none"
    property var devices: []
    property bool btLooking: false
    property var monitors: []
    property string screenState: ""
    property var screenUndoArgs: []
    property var screenKeepArgs: []
    property var layouts: ["us"]
    property var allLayouts: []
    property string busy: ""
    property string message: ""
    property bool messageBad: false
    property bool editing: false
    property var about: ({})
    property string updState: ""
    property var updList: []
    property var pointer: ({ speed: 0, natural: true, tap: true, touchpad: false, hide: false, enabled: true })
    property var keys: ({ repeat: "normal", numlock: false })
    property var battery: ({ battery: false, limitable: false, limit: 100, health: -1, cycles: -1 })
    property var idle: ({ lock: 10, off: 15, sleep: 20, plugged: 0, own: false })
    property var clock: ({ zone: "UTC", windows: false })
    property var zones: []
    property var defaults: []

    // "startup" is the Apps page, at what starts when you sign in.
    signal startupShown()
    function show(p) {
        loaded = true
        const start = p === "startup"
        if (start) p = "apps"
        // "wificode" is the Wi-Fi page, at the code of the network you're on.
        const code = p === "wificode"
        if (code) p = "wifi"
        if (p) page = p
        message = ""; messageBad = false
        open = true
        readPage()
        if (start) startupShown()
        if (code) readCode(["wifi-qr"])
        if (!allLayouts.length) layoutList.running = true
    }
    function hide() {
        if (screenState === "confirm") screenUndo()
        open = false
        const a = after
        after = null
        if (a) a()
    }
    function toggle() { if (open) hide(); else show("") }

    // -- Sound: straight from PipeWire, kept live only while the page shows --
    readonly property bool soundShown: open && page === "sound"
    readonly property var soundNodes: soundShown && Pipewire.ready
        ? Pipewire.nodes.values.filter(n => n.audio && !n.isStream) : []
    // Apps playing sound now (a stream out, not a recording), each with its own volume.
    function playing(n) {
        const c = n.properties ? n.properties["media.class"] : ""
        return c ? c === "Stream/Output/Audio" : !n.isSink
    }
    readonly property var streamNodes: soundShown && Pipewire.ready
        ? Pipewire.nodes.values.filter(n => n.audio && n.isStream && root.playing(n)) : []
    PwObjectTracker { objects: root.soundNodes.concat(root.streamNodes) }
    function appName(n) {
        const p = n.properties || {}
        return p["application.name"] || n.description || n.nickname || n.name || "an app"
    }
    readonly property var soundApps: streamNodes.map(n => ({ id: n.id, name: root.appName(n), app: true, inUse: false,
        volume: n.audio ? n.audio.volume : 0, muted: n.audio ? n.audio.muted : false }))
    function soundOf(n, def) {
        return { id: n.id, name: n.description || n.nickname || n.name, inUse: n === def,
                 volume: n.audio ? n.audio.volume : 0, muted: n.audio ? n.audio.muted : false,
                 bt: (n.properties || {})["api.bluez5.address"] || "" }
    }
    readonly property var outputs: soundNodes.filter(n => n.isSink).map(n => soundOf(n, Pipewire.defaultAudioSink))
    readonly property var inputs: soundNodes.filter(n => !n.isSink).map(n => soundOf(n, Pipewire.defaultAudioSource))
    // A Bluetooth headset's mode (music or calls), by its address. Read again
    // whenever the speakers change, since a switch replaces the headset's node,
    // and PipeWire moves it to calls by itself when an app opens its microphone.
    property var btAudio: ({})
    readonly property string btAddrs: outputs.map(o => o.bt).filter(a => a).join(" ")
    onBtAddrsChanged: btAudioLater.restart()
    onSoundShownChanged: if (soundShown) { btAudioLater.restart(); if (!voiceRead.running) voiceRead.running = true } else btAudio = ({})
    // Noise and echo out of the microphone: on, off, or none (not installed).
    property string voice: "none"
    Process {
        id: voiceRead
        command: ["reaper-settings", "voice"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = root.fields(text.trim())
                root.voice = f[0] === "voice" && f[1] ? f[1] : "none"
            }
        }
    }
    Timer { id: btAudioLater; interval: 250; onTriggered: if (root.soundShown && root.btAddrs && !btAudioRead.running) btAudioRead.running = true }
    Process {
        id: btAudioRead
        command: ["reaper-settings", "bt-audio"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = {}
                for (const line of text.split("\n")) {
                    const f = root.fields(line)
                    if (f[0] === "btaudio" && f.length >= 3) m[f[1].toUpperCase()] = f[2]
                }
                root.btAudio = m
            }
        }
    }
    function soundNode(id) { return soundNodes.find(n => n.id === id) || streamNodes.find(n => n.id === id) || null }

    GlobalShortcut {
        appid: "reaper"
        name: "preferences"
        description: "Open Reaper OS settings: Wi-Fi, Bluetooth, screens, sound, mouse, keyboard, printers, power, time, about"
        onPressed: root.toggle()
    }
    IpcHandler {
        target: "settingswindow"
        function open(page: string): void { root.show(page) }
        function toggle(): void { root.toggle() }
    }

    // -- Reading -----------------------------------------------------------
    function readPage() {
        if (page === "wifi" && !wifiRead.running) { wifiRead.command = ["reaper-settings", "wifi"]; wifiRead.running = true }
        else if (page === "bluetooth" && !btRead.running) { btRead.command = ["reaper-settings", "bt"]; btRead.running = true }
        else if (page === "screens") monRead.running = true
        else if (page === "keyboard") { kbRead.running = true; keysRead.running = true }
        else if (page === "mouse") pointerRead.running = true
        else if (page === "power") { batteryRead.running = true; idleRead.running = true }
        else if (page === "time") { timeRead.running = true; if (!zones.length) zoneList.running = true }
        else if (page === "about") aboutRead.running = true
        else if (page === "apps") { appsRead.running = true; startRead.running = true }
        else if (page === "addons") Addons.reload()
        else if (page === "printers" && !printersRead.running) printersRead.running = true
    }
    Timer {
        interval: 4000; repeat: true
        running: root.open && !root.busy.length && !root.editing && !root.wifiLooking && !root.btLooking
            && (root.page === "wifi" || root.page === "bluetooth" || root.page === "printers")
        onTriggered: root.readPage()
    }
    function fields(line) { return line.split("\t") }
    Process {
        id: wifiRead
        stdout: StdioCollector {
            onStreamFinished: {
                const nets = [], vpns = []
                let radio = "none"
                for (const line of text.split("\n")) {
                    const f = root.fields(line)
                    if (f[0] === "radio") radio = f[1]
                    else if (f[0] === "net" && f.length >= 7)
                        nets.push({ inUse: f[1] === "1", signal: parseInt(f[2]) || 0, locked: f[3] === "1",
                                    saved: f[4] === "1", enterprise: f[5] === "1", name: f.slice(6).join("\t") })
                    else if (f[0] === "vpn" && f.length >= 4) {
                        const name = f.slice(3).join("\t")
                        vpns.push({ key: "vpn\t" + name, vpn: true, active: f[1] === "1", kind: f[2], name: name })
                    } else if (f[0] === "vpnfile" && f.length >= 3) {
                        const path = f.slice(2).join("\t")
                        vpns.push({ key: "file\t" + path, vpnFile: true, kind: f[1], path: path, name: path.slice(path.lastIndexOf("/") + 1) })
                    }
                }
                root.wifiRadio = radio
                root.nets = nets.concat(vpns)
            }
        }
        onExited: root.wifiLooking = false
    }
    Process {
        id: btRead
        stdout: StdioCollector {
            onStreamFinished: {
                const devs = []
                let power = "none"
                for (const line of text.split("\n")) {
                    const f = root.fields(line)
                    if (f[0] === "power") power = f[1]
                    else if (f[0] === "dev" && f.length >= 6)
                        devs.push({ mac: f[1], paired: f[2] === "1", connected: f[3] === "1", kind: f[4], name: f.slice(5).join("\t") })
                }
                root.btPower = power
                root.devices = devs
            }
        }
        onExited: root.btLooking = false
    }
    Process {
        id: monRead
        command: ["hyprctl", "-j", "monitors", "all"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { const m = JSON.parse(text); if (Array.isArray(m)) root.monitors = m } catch (e) {}
            }
        }
    }
    Process {
        id: pointerRead
        command: ["reaper-settings", "pointer"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = { speed: 0, natural: true, tap: true, touchpad: false, hide: false, enabled: true }
                for (const line of text.split("\n")) {
                    const f = root.fields(line)
                    if (f[0] === "speed") p.speed = Number(f[1]) || 0
                    else if (f[0] === "natural") p.natural = f[1] === "1"
                    else if (f[0] === "tap") p.tap = f[1] === "1"
                    else if (f[0] === "touchpad") p.touchpad = f[1] === "1"
                    else if (f[0] === "hide") p.hide = f[1] === "1"
                    else if (f[0] === "enabled") p.enabled = f[1] !== "0"
                }
                root.pointer = p
            }
        }
    }
    Process {
        id: kbRead
        command: ["hyprctl", "-j", "devices"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const kbs = JSON.parse(text).keyboards || []
                    const kb = kbs.find(k => k.main) || kbs[0]
                    if (kb && kb.layout) root.layouts = kb.layout.split(",").filter(s => s.length)
                } catch (e) {}
            }
        }
    }
    Process {
        id: batteryRead
        command: ["reaper-settings", "battery"]
        stdout: StdioCollector {
            onStreamFinished: {
                const b = { battery: false, limitable: false, limit: 100, health: -1, cycles: -1 }
                for (const line of text.split("\n")) {
                    const f = root.fields(line)
                    if (f[0] === "battery") b.battery = f[1] === "1"
                    else if (f[0] === "limitable") b.limitable = f[1] === "1"
                    else if (f[0] === "limit" && ["60", "80", "100"].includes(f[1])) b.limit = Number(f[1])
                    else if (f[0] === "health" && /^-?\d+$/.test(f[1])) b.health = Number(f[1])
                    else if (f[0] === "cycles" && /^-?\d+$/.test(f[1])) b.cycles = Number(f[1])
                }
                root.battery = b
            }
        }
    }
    Process {
        id: idleRead
        command: ["reaper-settings", "idle"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = { lock: 10, off: 15, sleep: 20, plugged: 0, own: false }
                for (const line of text.split("\n")) {
                    const f = root.fields(line)
                    if (f[0] === "own") v.own = f[1] === "1"
                    else if (f[0] in v && /^[0-9]+$/.test(f[1] || "")) v[f[0]] = Number(f[1])
                }
                root.idle = v
            }
        }
    }
    Process {
        id: timeRead
        command: ["reaper-settings", "time"]
        stdout: StdioCollector {
            onStreamFinished: {
                const c = { zone: "UTC", windows: false }
                for (const line of text.split("\n")) {
                    const f = root.fields(line)
                    if (f[0] === "zone" && f[1]) c.zone = f[1]
                    else if (f[0] === "windows") c.windows = f[1] === "1"
                }
                root.clock = c
            }
        }
    }
    Process {
        id: zoneList
        command: ["reaper-settings", "time-zones"]
        stdout: StdioCollector {
            onStreamFinished: root.zones = text.split("\n").map(l => l.trim()).filter(l => /^[A-Za-z0-9_+\/-]+$/.test(l))
        }
    }
    Process {
        id: keysRead
        command: ["reaper-settings", "keys"]
        stdout: StdioCollector {
            onStreamFinished: {
                const k = { repeat: "normal", numlock: false }
                for (const line of text.split("\n")) {
                    const f = root.fields(line)
                    if (f[0] === "repeat" && ["slow", "normal", "fast"].includes(f[1])) k.repeat = f[1]
                    else if (f[0] === "numlock") k.numlock = f[1] === "1"
                }
                root.keys = k
            }
        }
    }
    Process {
        id: layoutList
        command: ["reaper-settings", "keyboard-layouts"]
        stdout: StdioCollector {
            onStreamFinished: {
                const all = []
                for (const line of text.split("\n")) {
                    const f = root.fields(line)
                    if (f[0] === "layout" && f.length >= 3) all.push([f[1], f[2]])
                }
                all.sort((a, b) => a[1].localeCompare(b[1]))
                root.allLayouts = all
            }
        }
    }

    // kind<TAB>KIND<TAB>id now, then app<TAB>KIND<TAB>id<TAB>name for each.
    function readDefaults(text) {
        const out = [], at = {}
        for (const line of String(text).split("\n")) {
            const f = line.split("\t")
            if (f[0] === "kind" && f.length >= 2 && !(f[1] in at)) { at[f[1]] = out.length; out.push({ kind: f[1], current: f[2] || "", apps: [] }) }
            else if (f[0] === "app" && f.length >= 4 && f[1] in at && /\.desktop$/.test(f[2])) out[at[f[1]]].apps.push({ id: f[2], name: f.slice(3).join("\t") })
        }
        return out
    }
    Process {
        id: appsRead
        command: ["reaper-settings", "apps"]
        stdout: StdioCollector { onStreamFinished: root.defaults = root.readDefaults(text) }
    }
    // printing<TAB>on|off|none, then printer<TAB>default<TAB>state<TAB>via<TAB>jobs<TAB>page<TAB>name<TAB>what it is.
    property string printing: ""
    property var printers: []
    Process {
        id: printersRead
        command: ["reaper-settings", "printers"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                let on = "none"
                for (const line of text.split("\n")) {
                    const f = line.split("\t")
                    if (f[0] === "printing") on = f[1] || "none"
                    else if (f[0] === "printer" && f.length >= 8 && f[6].length)
                        out.push({ def: f[1] === "1", state: f[2], via: f[3], jobs: parseInt(f[4]) || 0,
                                   page: /^http:\/\/[A-Za-z0-9.-]+\/$/.test(f[5]) ? f[5] : "", name: f[6], info: f.slice(7).join("\t") })
                }
                root.printing = on
                root.printers = out
            }
        }
    }
    // start<TAB>id<TAB>on<TAB>who<TAB>name, for each app that starts at sign-in.
    property var startups: []
    property bool startupsRead: false
    Process {
        id: startRead
        command: ["reaper-settings", "startup"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const line of text.split("\n")) {
                    const f = line.split("\t")
                    if (f[0] === "start" && f.length >= 5 && /\.desktop$/.test(f[1]))
                        out.push({ id: f[1], on: f[2] === "1", who: f[3], name: f.slice(4).join("\t") })
                }
                root.startups = out
                root.startupsRead = true
            }
        }
    }
    // The apps that could start too, as the launcher sees them.
    readonly property var installedApps: page === "apps" ? DesktopEntries.applications.values
        .filter(e => e && !e.noDisplay && /^[A-Za-z0-9_][A-Za-z0-9_.+-]{0,140}$/.test(e.id || ""))
        .map(e => ({ id: e.id + ".desktop", name: e.name || e.id }))
        .sort((a, b) => a.name.localeCompare(b.name)) : []
    Process {
        id: aboutRead
        command: ["reaper-settings", "about"]
        stdout: StdioCollector {
            onStreamFinished: {
                const a = {}
                for (const line of text.split("\n")) {
                    const f = root.fields(line)
                    if (f.length >= 2 && f[1].length) a[f[0]] = f.slice(1).join("\t")
                }
                root.about = a
            }
        }
    }
    // reaper-update --check: 0 and one "package have want" line each when
    // something is newer, 1 when up to date, 2 when it couldn't look.
    Process {
        id: updCheck
        command: ["reaper-update", "--check"]
        stdout: StdioCollector { id: updOut }
        onExited: code => {
            root.updList = updOut.text.split("\n").filter(l => l.trim().length)
            root.updState = code === 0 && root.updList.length ? "some" : code === 1 ? "none" : "failed"
            if (root.updState === "none") { root.updState = "looking"; othersCheck.running = true }
        }
    }
    // reaper-update --others, once Reaper OS itself is current: "arch N" and
    // "firmware N", what else > update would bring.
    Process {
        id: othersCheck
        command: ["reaper-update", "--others"]
        stdout: StdioCollector { id: othersOut }
        onExited: code => {
            const n = { arch: 0, firmware: 0 }
            for (const line of othersOut.text.split("\n")) {
                const m = /^(arch|firmware) ([0-9]+)$/.exec(line.trim())
                if (m) n[m[1]] = parseInt(m[2])
            }
            root.updOthers = n
            root.updState = n.arch + n.firmware > 0 ? "others" : "none"
        }
    }
    function updateCheck() {
        if (updCheck.running || othersCheck.running) return
        updState = "looking"
        updCheck.running = true
    }
    function updateRun() {
        Quickshell.execDetached(["reaper-terminal", "--hold", "--title", "Reaper OS update", "reaper-update"])
        updState = ""
        hide()
    }

    // -- Doing -------------------------------------------------------------
    // One thing at a time: what it says while running, what it says after,
    // what it says if it fails, and what to read again.
    // The code to join a saved network or the hotspot, read when you ask for it
    // and forgotten when you go back: { name, rows }.
    property var wifiCode: null
    function parseCode(text) {
        const lines = String(text).split("\n")
        const head = (lines[0] || "").split("\t")
        if (head[0] !== "qr") return { why: head[0] === "fail" ? head.slice(1).join(" ") : "" }
        const n = parseInt(head[1])
        const rows = lines.slice(1, n + 1)
        if (!(n >= 21) || rows.length !== n || rows.some(r => !/^[01]+$/.test(r) || r.length !== n)) return { why: "" }
        return { name: head.slice(2).join(" "), rows: rows }
    }
    function readCode(args) {
        if (codeRead.running) return
        codeRead.command = ["reaper-settings"].concat(args)
        codeRead.running = true
    }
    Process {
        id: codeRead
        stdout: StdioCollector {
            onStreamFinished: {
                const c = root.parseCode(text)
                if (c.rows) { root.wifiCode = c; root.message = "" }
                else { root.message = "Couldn't make the code" + (c.why ? ": " + c.why : ""); root.messageBad = true }
            }
        }
    }
    onOpenChanged: if (!open) wifiCode = null

    property var job: null
    property string pending: ""
    function run(args, busyText, doneText, failText, then, input) {
        if (act.running) return
        job = { done: doneText, fail: failText, then: then || null }
        busy = busyText
        message = ""; messageBad = false
        pending = input || ""
        act.command = ["reaper-settings"].concat(args)
        act.running = true
    }
    // reaper-settings always ends with "ok" or "fail<TAB>why"; no "ok" is a failure.
    Process {
        id: act
        stdinEnabled: true
        stdout: StdioCollector {
            onStreamFinished: {
                const j = root.job
                root.job = null
                root.busy = ""
                if (!j) return
                const out = text.trim().split("\n").pop() || ""
                const ok = out === "ok"
                const why = out.startsWith("fail\t") ? out.slice(5) : ""
                root.message = ok ? j.done : j.fail + (why ? ": " + why : "")
                root.messageBad = !ok
                if (j.then) j.then(ok)
                root.readPage()
            }
        }
        onStarted: {
            write(root.pending + "\n")
            root.pending = ""
            stdinEnabled = false
        }
        onExited: stdinEnabled = true
    }

    function screenArgs(m) {
        const hz = (m.refreshRate || 60).toFixed(2).replace(/\.?0+$/, "")
        const src = m.mirrorOf !== undefined && String(m.mirrorOf) !== "none"
            ? root.monitors.find(o => String(o.id) === String(m.mirrorOf)) : null
        return [m.name, m.width + "x" + m.height + "@" + hz, src ? "mirror:" + src.name : m.x + "x" + m.y,
                String(Math.round((m.scale || 1) * 1000) / 1000), String((m.transform || 0) % 4), m.disabled ? "0" : "1"]
    }
    function screenUndo() {
        const a = screenUndoArgs
        screenState = ""
        if (a.length) run(["screen"].concat(a), "Putting it back...", "Put back as it was.", "Couldn't put it back")
    }

    property real reveal: open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Motion.ms(root.open ? 380 : 180); easing.type: root.open ? Easing.OutCubic : Easing.InCubic } }

    LazyLoader {
        active: root.loaded
        PanelWindow {
            id: win
            visible: root.open || root.reveal > 0
            screen: {
                const m = Hyprland.focusedMonitor
                for (const s of Quickshell.screens) if (m && s.name === m.name) return s
                return Quickshell.screens[0]
            }
            anchors { top: true; bottom: true; left: true; right: true }
            color: Qt.rgba(0x0b / 255, 0x0a / 255, 0x0d / 255, 0.55 * root.reveal)
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-settings"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: clickArea }
            Item { id: clickArea; width: root.open ? win.width : 0; height: root.open ? win.height : 0 }

            SettingsPanel {
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                id: panel
                x: Math.round((win.width - width) / 2)
                y: Math.round((win.height - height) / 2)
                reveal: root.reveal
                animate: !Motion.reduced
                reaperMeta: SceneFiles.sprites || reaperMeta
                wifiRadio: root.wifiRadio
                nets: root.nets
                wifiLooking: root.wifiLooking
                btPower: root.btPower
                devices: root.devices
                btLooking: root.btLooking
                monitors: root.monitors
                screenState: root.screenState
                layouts: root.layouts
                allLayouts: root.allLayouts
                busy: root.busy
                message: root.message
                messageBad: root.messageBad
                about: root.about
                updState: root.updState
                updList: root.updList
                pointer: root.pointer
                keys: root.keys
                battery: root.battery
                idle: root.idle
                clock: root.clock
                zones: root.zones
                defaults: root.defaults
                printing: root.printing
                printers: root.printers
                onPrinterDefault: name => root.run(["printer-default", name], "Changing it...",
                    name.replace(/_/g, " ") + " is yours now: apps print to it first.", "Couldn't change it")
                onPrinterTest: name => root.run(["printer-test", name], "Sending a page...",
                    "A test page is on its way to " + name.replace(/_/g, " ") + ".", "It didn't print")
                onPrinterClear: name => root.run(["printer-clear", name], "Clearing it...",
                    "Nothing's waiting for " + name.replace(/_/g, " ") + " now.", "Couldn't clear it")
                onPrinterPage: url => { root.hide(); Qt.openUrlExternally(url) }   // a printer's own page, or CUPS's to add one
                startups: root.startups
                startupsRead: root.startupsRead
                qr: root.wifiCode
                hotspotOn: Hotspot.on
                hotspotName: Hotspot.name
                onWifiShare: name => root.readCode(["wifi-qr", name])
                onHotspotShare: root.readCode(["hotspot-qr"])
                onQrClosed: root.wifiCode = null
                installed: root.installedApps
                onStartupSet: (id, on) => {
                    const s = root.startups.find(x => x.id === id)
                    root.run(["startup-set", id, on ? "on" : "off"], "Changing it...",
                             (s ? s.name : "It") + (on ? " starts when you sign in." : " won't start by itself any more."), "Couldn't change it",
                             ok => { if (ok) startRead.running = true })
                }
                onStartupAdd: id => {
                    const a = root.installedApps.find(x => x.id === id)
                    root.run(["startup-add", id], "Adding it...", (a ? a.name : "It") + " starts when you sign in.", "Couldn't add it",
                             ok => { if (ok) startRead.running = true })
                }
                onStartupRemove: id => {
                    const s = root.startups.find(x => x.id === id)
                    root.run(["startup-remove", id], "Removing it...", (s ? s.name : "It") + " won't start by itself any more.", "Couldn't remove it",
                             ok => { if (ok) startRead.running = true })
                }
                onAppDefault: (kind, id) => {
                    const d = root.defaults.find(x => x.kind === kind)
                    const a = d ? d.apps.find(x => x.id === id) : null
                    root.run(["app-default", kind, id], "Changing it...", (a ? a.name : "It") + " opens them now.", "Couldn't change it",
                             ok => { if (ok) appsRead.running = true })
                }
                look: ({ font: Look.font, size: Look.size, titles: Look.titles, reduceMotion: Look.reduceMotion,
                         cursor: Look.cursor, sounds: Sound.ui, apps: Look.apps, season: Look.season,
                         weather: Look.weatherScene, sync: Look.sync, tearing: Look.tearing, clock12: Look.clock12, nights: Look.nights, resume: Look.resume })
                fontChoices: Look.fonts
                textSizes: Look.sizes
                cursorSizes: Look.cursors
                seasonChoices: Look.seasons
                screenPrefs: Look.screens
                timeChoices: Look.times
                addons: Addons.all
                onAddonSet: (name, on) => Addons.set(name, on)
                onAddonOpen: name => { root.hide(); Addons.toggle(name) }
                onAddonReload: Addons.reload()
                onAddonFolder: Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && xdg-open "$1"', "sh", Addons.dir])
                // A fresh one from the moon example, named my-addon, my-addon-2 and so on.
                onAddonNew: {
                    let n = "my-addon", i = 1
                    while (Addons.all.some(a => a.name === n)) n = "my-addon-" + (++i)
                    Quickshell.execDetached(["sh", "-c", 'reaper-addon new "$1" >/dev/null && xdg-open "$(reaper-addon dir)/$1"', "sh", n])
                }
                onLookSet: (key, value) => Look.set(key, value)
                onLookReset: Look.reset()
                onSoundsSet: on => Sound.set(on, Sound.ambience)
                onPointerSet: (speed, natural, tap) => root.run(["pointer", String(speed), natural ? "1" : "0", tap ? "1" : "0", "save"],
                    "Changing the pointer...", "Done.", "Couldn't change the pointer",
                    ok => { if (ok) root.pointer = Object.assign({}, root.pointer, { speed: speed, natural: natural, tap: tap }) })
                onPointerHideSet: on => root.run(["pointer-hide", on ? "1" : "0", "save"],
                    "Changing the pointer...", on ? "Done. It hides while you type." : "Done. It stays while you type.", "Couldn't change the pointer",
                    ok => { if (ok) root.pointer = Object.assign({}, root.pointer, { hide: on }) })
                onTouchpadSet: on => root.run(["touchpad", on ? "on" : "off"],
                    on ? "Switching the touchpad on..." : "Switching the touchpad off...",
                    on ? "Done. The touchpad is on." : "Done. It comes back when you sign in again, or with the touchpad key.",
                    "Couldn't switch the touchpad",
                    ok => { if (ok) root.pointer = Object.assign({}, root.pointer, { enabled: on }) })
                outputs: root.outputs
                inputs: root.inputs
                soundApps: root.soundApps
                onSoundUse: id => {
                    const n = root.soundNode(id)
                    if (!n) return
                    if (n.isSink) Pipewire.preferredDefaultAudioSink = n
                    else Pipewire.preferredDefaultAudioSource = n
                }
                onSoundVolume: (id, v) => { const n = root.soundNode(id); if (n && n.audio) { n.audio.muted = false; n.audio.volume = v } }
                onSoundMute: (id, m) => { const n = root.soundNode(id); if (n && n.audio) n.audio.muted = m }
                btAudio: root.btAudio
                voice: root.voice
                onVoiceSet: on => root.run(["voice", on ? "on" : "off"],
                    on ? "Cleaning up your voice; the sound stops for a moment..." : "Back to the plain microphone; the sound stops for a moment...",
                    on ? "Done. Apps hear your voice with the noise and echo taken out." : "Done. Apps hear your microphone as it is.",
                    "Couldn't change the microphone",
                    ok => { if (ok) root.voice = on ? "on" : "off" })
                onSoundBtMode: (addr, mode) => root.run(["bt-audio", addr, mode],
                    mode === "calls" ? "Switching the headset to calls..." : "Switching the headset to music...",
                    mode === "calls" ? "Done. Its microphone is on, and music sounds thinner until you switch back."
                                     : "Done. Music sounds its best, and its microphone is off.",
                    "Couldn't switch the headset",
                    ok => { if (ok) { const m = Object.assign({}, root.btAudio); m[addr.toUpperCase()] = mode; root.btAudio = m } })
                bond: Bond.known
                onForgetMe: Bond.forget()
                onPasswordChange: (current, next) => root.run(["password"], "Changing your password...",
                    "Your password is changed. Use the new one from now on.", "Couldn't change your password",
                    ok => { if (ok) panel.passwordDone() }, current + "\n" + next)
                onUpdateCheck: root.updateCheck()
                onUpdateRun: root.updateRun()
                focus: true
                onEditingChanged: root.editing = editing
                Connections {
                    target: root
                    function onOpenChanged() { if (root.open) { panel.show(root.page); panel.forceActiveFocus() } }
                    function onStartupShown() { panel.show("apps"); panel.appsView = "start" }
                }
                Component.onCompleted: { show(root.page); forceActiveFocus() }
                onPageShown: p => { if (root.page !== p) { root.page = p; root.readPage() } }

                onWifiRadioSet: on => root.run(["wifi-radio", on ? "on" : "off"],
                    on ? "Switching Wi-Fi on..." : "Switching Wi-Fi off...", on ? "Wi-Fi is on." : "Wi-Fi is off.", "Wi-Fi didn't switch")
                onWifiScan: {
                    root.wifiLooking = true
                    wifiRead.command = ["reaper-settings", "wifi", "scan"]
                    if (!wifiRead.running) wifiRead.running = true
                }
                onWifiJoin: (name, password) => root.run(["wifi-join", name], "Connecting to " + name + "...",
                    "Connected to " + name + ".", "Couldn't join " + name, null, password)
                onWifiLeave: name => root.run(["wifi-leave", name], "Leaving " + name + "...", "Disconnected.", "Couldn't leave " + name)
                onWifiForget: name => root.run(["wifi-forget", name], "Forgetting " + name + "...",
                    "Forgot " + name + ".", "Couldn't forget " + name)
                onVpnUp: name => root.run(["vpn-up", name], "Switching " + name + " on...", name + " is on.", "Couldn't switch " + name + " on")
                onVpnDown: name => root.run(["vpn-down", name], "Switching " + name + " off...", name + " is off.", "Couldn't switch " + name + " off")
                onVpnForget: name => root.run(["vpn-forget", name], "Forgetting " + name + "...", "Forgot " + name + ".", "Couldn't forget " + name)
                onVpnAdd: path => root.run(["vpn-add", path], "Adding the VPN...", "Added. Switch it on when you want it.", "Couldn't add it")
                onWifiTerminal: {
                    root.hide()
                    Quickshell.execDetached(["reaper-terminal", "--title", "Wi-Fi", "nmtui"])
                }
                onBtPowerSet: on => root.run(["bt-power", on ? "on" : "off"],
                    on ? "Switching Bluetooth on..." : "Switching Bluetooth off...",
                    on ? "Bluetooth is on." : "Bluetooth is off.", "Bluetooth didn't switch")
                onBtScan: {
                    root.btLooking = true
                    btRead.command = ["reaper-settings", "bt", "scan"]
                    if (!btRead.running) btRead.running = true
                }
                onBtPair: mac => root.run(["bt-pair", mac], "Pairing... say yes on the device if it asks.",
                    "Paired and connected.", "Couldn't pair")
                onBtConnect: mac => root.run(["bt-connect", mac], "Connecting...", "Connected.", "Couldn't connect")
                onBtDisconnect: mac => root.run(["bt-disconnect", mac], "Disconnecting...", "Disconnected.", "Couldn't disconnect")
                onBtForget: mac => root.run(["bt-forget", mac], "Forgetting it...", "Forgotten.", "Couldn't forget it")

                onScreenTry: (name, mode, position, scale, rotation, on) => {
                    const m = root.monitors.find(x => x.name === name)
                    root.screenUndoArgs = m ? root.screenArgs(m) : []
                    root.screenKeepArgs = [name, mode, position, scale, String(rotation), on ? "1" : "0"]
                    root.screenState = "trying"
                    root.run(["screen"].concat(root.screenKeepArgs), "Changing " + name + "...",
                        "Keep it, or it goes back by itself.", "Couldn't change " + name,
                        ok => root.screenState = ok ? "confirm" : "")
                }
                onScreenKeep: {
                    root.screenState = ""
                    root.run(["screen"].concat(root.screenKeepArgs).concat(["save"]), "Saving...",
                        "Kept. It stays like this after you log in again.", "Couldn't save it")
                }
                onScreenUndo: root.screenUndo()
                onKeyboardSet: list => root.run(["keyboard", list.join(","), "save"], "Changing the keyboard...",
                    list.length > 1 ? "Done. Alt+Shift switches layouts." : "Done.", "Couldn't change the keyboard",
                    ok => { if (ok) root.layouts = list })
                onKeysSet: (repeat, numlock) => root.run(["keys", repeat, numlock ? "1" : "0", "save"], "Changing the keys...",
                    "Done.", "Couldn't change the keys",
                    ok => { if (ok) root.keys = { repeat: repeat, numlock: numlock } })
                onIdleSet: (which, minutes) => root.run(["idle", which, String(minutes)], "Changing the wait...",
                    "Done.", "Couldn't change it",
                    ok => { if (ok) { const v = Object.assign({}, root.idle); v[which] = minutes; root.idle = v } })
                onBatteryLimitSet: limit => root.run(["battery", String(limit)], "Setting the battery...",
                    limit === 100 ? "Done. It charges full." : "Done. It stops at " + limit + "%.", "Couldn't set the battery",
                    ok => { if (ok) root.battery = Object.assign({}, root.battery, { battery: true, limitable: true, limit: limit }) })
                onZoneSet: zone => root.run(["time-zone", zone], "Moving the clock...",
                    "Done. The clock follows " + zone.split("/").pop().replace(/_/g, " ") + " time.", "Couldn't change the time zone",
                    ok => { if (ok) root.clock = { zone: zone, windows: root.clock.windows } })
                onWindowsClockSet: on => root.run(["time-windows", on ? "1" : "0"], "Setting the clock...",
                    on ? "Done. Windows and Reaper OS agree on the time." : "Done.", "Couldn't set the clock",
                    ok => { if (ok) root.clock = { zone: root.clock.zone, windows: on } })
                onCloseRequested: root.hide()
            }
        }
    }
}
