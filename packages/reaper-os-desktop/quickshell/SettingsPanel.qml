// The Settings window's insides: Wi-Fi, Bluetooth, screens, sound, the mouse, the keyboard,
// how the desktop reads (Look) and what makes it easier to use (Access), in the desktop's look, the reaper on the left reacting to what happens.
// Up and Down move through a list, Enter does the obvious thing, Tab and
// Shift+Tab change page, Esc closes. Screens ask "keep these?" and go back by
// themselves after 15 seconds, so a screen that goes black fixes itself.
// Pure QtQuick: SettingsWindow.qml feeds it what reaper-settings and Hyprland
// report and runs what it asks for, so it can be previewed alone.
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

    // What the system says, from SettingsWindow.qml.
    property string wifiRadio: "none"          // on | off | none
    property var nets: []                      // { name, inUse, signal, locked, saved, enterprise },
                                               // then { key, vpn, active, kind, name } and
                                               // { key, vpnFile, kind, path, name } after the networks
    property bool wifiLooking: false
    property string btPower: "none"
    property var devices: []                   // { mac, paired, connected, kind, name }
    property bool btLooking: false
    property var monitors: []                  // hyprctl -j monitors all
    property string screenState: ""            // "" | trying | confirm
    property var layouts: ["us"]               // what the keyboard has now, first is the default
    property var allLayouts: []                // [code, name]
    property string busy: ""                   // what's happening now, said plainly
    property string message: ""                // how the last thing went
    property bool messageBad: false
    property var about: ({})                   // reaper-settings about: name, version, kind, kernel, desktop, shell, up
    property string updState: ""               // "" | looking | none | some | others | failed
    property var updList: []                   // "package have want" lines from reaper-update --check
    property var updOthers: ({ arch: 0, firmware: 0 })   // reaper-update --others, when Reaper OS is current
    property var outputs: []                   // { id, name, inUse, volume 0-1, muted, bt }: speakers, headphones
    property var btAudio: ({})                 // headset address: music, calls or off
    property string voice: "none"              // noise and echo out of the mic: on, off, none
    property var inputs: []                    // the same, for microphones
    property var soundApps: []                 // { id, name, volume, muted }: apps playing sound now
    property var pointer: ({ speed: 0, natural: true, tap: true, touchpad: false, hide: false, enabled: true })
    property var keys: ({ repeat: "normal", numlock: false })
    property var battery: ({ battery: false, limitable: false, limit: 100, health: -1, cycles: -1 })
    // The battery's wear, in words: what it holds against new, and how many
    // charges it has been through when the laptop counts them.
    function healthText(b) {
        if (!b || !(b.health >= 0)) return ""
        let t = "Health: it holds " + Math.min(100, b.health) + "% of what it did new"
        if (b.cycles > 0) t += ", after " + b.cycles + (b.cycles === 1 ? " charge" : " charges")
        t += "."
        if (b.health < 60) t += " A new battery would last noticeably longer."
        return t
    }
    property var clock: ({ zone: "UTC", windows: false })   // reaper-settings time
    property var idle: ({ lock: 10, off: 15, sleep: 20, plugged: 0, own: false })   // reaper-settings idle
    property var zones: []                     // every time zone, like "Europe/Paris"
    // reaper-settings apps: [{ kind: "browser", current: "firefox.desktop", apps: [{ id, name }] }]
    property var defaults: []
    property int appRow: 0                     // the kind Left and Right change
    // The Apps page's other half: what starts when you sign in.
    property string appsView: "open"           // open | start
    property var startups: []                  // reaper-settings startup: { id, on, who (mine|system|changed), name }
    property bool startupsRead: false
    // A saved network or the hotspot as a code a phone's camera joins:
    // { name, rows: ["0110...", ...] } from reaper-settings wifi-qr.
    property var qr: null
    property bool hotspotOn: false
    property string hotspotName: ""
    property var installed: []                 // { id: "x.desktop", name }: apps that can be added
    property string startFilter: ""
    property int startRow: 0
    onStartupsChanged: startRow = Math.max(0, Math.min(startRow, startups.length - 1))
    readonly property var startMatches: {
        const f = startFilter.trim().toLowerCase()
        if (!f.length) return []
        const has = {}
        for (const s of startups) if (s.on) has[s.id] = true
        const hits = installed.filter(a => !has[a.id] && a.name.toLowerCase().indexOf(f) >= 0)
        const first = hits.filter(a => a.name.toLowerCase().startsWith(f))
        return first.concat(hits.filter(a => first.indexOf(a) < 0)).slice(0, 3)
    }
    // Called last from a found app's row, which goes away as the list changes.
    function addStart(id) {
        if (busy.length) return
        startField.input.text = ""
        startupAdd(id)
    }
    function startHint(s) {
        return s.who === "mine" ? "you added it" : s.who === "changed" ? "came with it, changed" : "came with it"
    }
    property string bond: ""                   // how long the reaper has known you (Bond.qml)
    property bool forgetAsk: false             // "make him forget you" pressed once
    // How the desktop reads, from Look.qml and Sound.qml.
    property var look: ({ font: "pixel", size: 100, titles: "blackletter", reduceMotion: false, cursor: 24, sounds: false, apps: true, season: "auto", weather: true, sync: true, tearing: false, clock12: false, nights: false, resume: true })
    property var fontChoices: [["pixel", "Pixel", "Jersey 10"], ["blackletter", "Blackletter", "Jacquarda Bastarda 9"],
                               ["clear", "Clear", "Atkinson Hyperlegible"], ["reading", "Easy reading", "Lexend"],
                               ["terminal", "Terminal", "monospace"]]
    property var textSizes: [80, 90, 100, 115, 130, 150]
    property var cursorSizes: [24, 48, 64, 96]
    property var seasonChoices: ["auto", "spring", "summer", "autumn", "winter"]
    property var screenPrefs: ({})              // Look.screens: { name: { bar: false, reaper: false, time, season } }
    property var timeChoices: ["auto", "night", "dawn", "day", "dusk"]
    property var addons: []                    // reaper-addon list: { name, bar, panel, on, about }
    property string printing: ""               // on, off (CUPS not answering), none (not installed); "" before the first read
    property var printers: []                  // { name, def, state, via, jobs, page, info }

    signal wifiRadioSet(bool on)
    signal wifiScan()
    signal wifiJoin(string name, string password)
    signal wifiLeave(string name)
    signal wifiForget(string name)
    signal vpnUp(string name)
    signal vpnDown(string name)
    signal vpnForget(string name)
    signal vpnAdd(string path)
    signal wifiTerminal()
    signal wifiShare(string name)
    signal hotspotShare()
    signal qrClosed()
    signal btPowerSet(bool on)
    signal btScan()
    signal btPair(string mac)
    signal btConnect(string mac)
    signal btDisconnect(string mac)
    signal btForget(string mac)
    signal screenTry(string name, string mode, string position, string scale, int rotation, bool on)
    signal screenKeep()
    signal screenUndo()
    signal keyboardSet(var layouts)
    signal soundUse(int id)
    signal soundVolume(int id, real volume)
    signal soundMute(int id, bool muted)
    signal soundBtMode(string address, string mode)
    signal voiceSet(bool on)
    signal pointerSet(real speed, bool natural, bool tap)
    signal pointerHideSet(bool on)
    signal touchpadSet(bool on)
    signal keysSet(string repeat, bool numlock)
    signal batteryLimitSet(int limit)
    signal idleSet(string which, int minutes)
    signal zoneSet(string zone)
    signal windowsClockSet(bool on)
    signal appDefault(string kind, string id)
    signal startupSet(string id, bool on)
    signal startupAdd(string id)
    signal startupRemove(string id)
    signal updateCheck()
    signal updateRun()
    signal forgetMe()
    signal passwordChange(string current, string next)
    signal lookSet(string key, var value)
    signal lookReset()
    signal soundsSet(bool on)
    signal printerDefault(string name)
    signal printerTest(string name)
    signal printerClear(string name)
    signal printerPage(string url)
    signal addonSet(string name, bool on)
    signal addonOpen(string name)
    signal addonNew()
    signal addonFolder()
    signal addonReload()
    signal pageShown(string page)
    signal closeRequested()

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

    readonly property var pages: [["wifi", "Wi-Fi"], ["bluetooth", "Bluetooth"], ["screens", "Screens"], ["sound", "Sound"], ["mouse", "Mouse"], ["keyboard", "Keyboard"], ["printers", "Printers"], ["power", "Power"], ["time", "Time"], ["apps", "Apps"], ["look", "Look"], ["access", "Access"], ["addons", "Add-ons"], ["about", "About"]]
    property string page: "wifi"
    readonly property int pageNo: pages.findIndex(p => p[0] === page)
    function show(p) {
        if (pages.some(x => x[0] === p)) page = p
        pageShown(page)
    }
    onPageChanged: {
        pageScroll.contentY = 0
        forgetAsk = false
        passwordDone()
        if (qr) qrClosed()
        password = ""
        passFocus = false
        layoutFilter = ""
        zoneFilter = ""
        keySink.forceActiveFocus()
        pageShown(page)
    }
    Item { id: keySink; focus: true }

    // -- Wi-Fi -------------------------------------------------------------
    property string wifiSel: ""
    property string password: ""
    // A VPN or a file can share a network's name, so rows are picked by key.
    function netKey(n) { return n.key || n.name }
    readonly property int wifiIndex: nets.findIndex(n => netKey(n) === wifiSel)
    readonly property bool hasWifiNets: nets.some(n => !n.vpn && !n.vpnFile)
    readonly property bool hasVpnRows: nets.some(n => n.vpn || n.vpnFile)
    readonly property var wifiNet: wifiIndex >= 0 ? nets[wifiIndex] : null
    // Looked up here, not through wifiIndex, which may not have caught up yet:
    // when the picked row is gone, the first one is picked.
    onNetsChanged: if (nets.length && !nets.some(n => netKey(n) === wifiSel)) wifiSel = netKey(nets[0])
    function wifiHint(n) {
        if (n.vpnFile) return (n.kind === "wireguard" ? "WireGuard" : "OpenVPN") + " file in Downloads"
        if (n.vpn) return n.active ? "VPN, on" : "VPN"
        if (n.inUse) return "connected"
        if (n.saved) return "saved"
        if (n.enterprise) return "work or school"
        return n.locked ? "locked" : "open"
    }
    function wifiGo() {
        const n = wifiNet
        if (!n || busy.length) return
        if (n.vpnFile) { vpnAdd(n.path); return }
        if (n.vpn) { if (!n.active) vpnUp(n.name); return }
        if (n.inUse) return
        if (n.enterprise && !n.saved) { wifiTerminal(); return }
        if (n.locked && !n.saved && !password.length) { askPassword(); return }
        wifiJoin(n.name, n.saved ? "" : password)
        password = ""
        passFocus = false
        keySink.forceActiveFocus()
    }

    // -- Bluetooth ---------------------------------------------------------
    property string btSel: ""
    readonly property int btIndex: devices.findIndex(d => d.mac === btSel)
    readonly property var btDev: btIndex >= 0 ? devices[btIndex] : null
    onDevicesChanged: if (devices.length && !devices.some(d => d.mac === btSel)) btSel = devices[0].mac
    function kindName(kind) {
        return ({ "audio-headset": "headphones", "audio-headphones": "headphones", "audio-card": "speaker",
                  "input-keyboard": "keyboard", "input-mouse": "mouse", "input-tablet": "drawing tablet",
                  "input-gaming": "controller", "phone": "phone", "computer": "computer" })[kind] || ""
    }
    function btHint(d) {
        const what = kindName(d.kind)
        if (d.connected) return what ? what + ", connected" : "connected"
        if (d.paired) return what || "yours"
        return "new"
    }
    function btGo() {
        const d = btDev
        if (!d || busy.length) return
        if (d.connected) return
        if (d.paired) btConnect(d.mac); else btPair(d.mac)
    }

    // -- Screens -----------------------------------------------------------
    property string screenSel: ""
    readonly property int screenIndex: monitors.findIndex(m => m.name === screenSel)
    readonly property var selScreen: screenIndex >= 0 ? monitors[screenIndex] : null
    readonly property var baseScales: [1, 1.25, 1.5, 1.75, 2, 2.5, 3]
    property var scales: baseScales
    readonly property var turns: ["upright", "turned right", "upside down", "turned left"]
    readonly property var basePlaces: [["where it is", ""], ["on its own", "auto"], ["to the left", "auto-left"],
                                       ["to the right", "auto-right"], ["above", "auto-up"], ["below", "auto-down"]]
    // Or the same picture as another screen, for a projector or a TV. Not one
    // that is itself showing another's picture.
    function screenLabel(n) { return /^eDP/.test(n) ? "the laptop's" : n + "'s" }
    function mirrorName(m) {
        if (!m || m.mirrorOf === undefined || m.mirrorOf === null || String(m.mirrorOf) === "none") return ""
        const s = monitors.find(o => String(o.id) === String(m.mirrorOf) || o.name === m.mirrorOf)
        return s ? s.name : ""
    }
    function placesFor(sel) {
        return basePlaces.concat(monitors.filter(o => o.name !== sel && !o.disabled && !mirrorName(o))
                                         .map(o => ["same picture as " + screenLabel(o.name), "mirror:" + o.name]))
    }
    readonly property var places: placesFor(screenSel)
    readonly property var place: places[Math.max(0, Math.min(places.length - 1, placeIndex))]
    property var modes: []
    property int modeIndex: 0
    property int scaleIndex: 0
    property int turn: 0
    property int placeIndex: 0
    property bool screenOn: true
    property bool screenDirty: false
    onMonitorsChanged: {
        if (screenIndex < 0 && monitors.length) {
            const f = monitors.find(m => m.focused) || monitors[0]
            screenSel = f.name
        }
        if (!screenDirty) screenReset()
    }
    onScreenSelChanged: screenReset()
    function modeList(m) {
        const seen = {}
        const out = []
        for (const s of (m.availableModes || [])) {
            const r = /^(\d+)x(\d+)@([\d.]+)/.exec(s)
            if (!r) continue
            const md = { w: parseInt(r[1]), h: parseInt(r[2]), hz: parseFloat(r[3]) }
            const key = md.w + "x" + md.h + "@" + Math.round(md.hz)
            if (seen[key]) continue
            seen[key] = true
            out.push(md)
        }
        if (!out.length && m.width) out.push({ w: m.width, h: m.height, hz: m.refreshRate || 60 })
        out.sort((a, b) => (b.w * b.h - a.w * a.h) || (b.hz - a.hz))
        return out
    }
    function screenReset() {
        const m = monitors.find(x => x.name === screenSel) || null
        screenDirty = false
        if (!m) { modes = []; return }
        modes = modeList(m)
        let best = 0, bestD = 1e9
        for (let i = 0; i < modes.length; ++i) {
            const d = (modes[i].w === m.width && modes[i].h === m.height ? 0 : 1e6) + Math.abs(modes[i].hz - (m.refreshRate || 60))
            if (d < bestD) { bestD = d; best = i }
        }
        modeIndex = best
        // The zoom it has now is always one of the choices, even an odd one.
        const cur = Math.round((m.scale || 1) * 1000) / 1000
        scales = baseScales.indexOf(cur) >= 0 ? baseScales : baseScales.concat([cur]).sort((a, b) => a - b)
        scaleIndex = scales.indexOf(cur)
        turn = (m.transform || 0) % 4
        const mi = mirrorName(m)
        placeIndex = mi ? Math.max(0, placesFor(m.name).findIndex(p => p[1] === "mirror:" + mi)) : 0
        screenOn = !m.disabled
    }
    function modeText(md) { return md ? md.w + " x " + md.h + "  " + Math.round(md.hz) + " Hz" : "" }
    function shownScreens() { return monitors.filter(m => !m.disabled || m.name === screenSel) }
    function screenApply() {
        const m = selScreen
        if (!m || busy.length || screenState.length) return
        const md = modes[modeIndex]
        const pos = place[1] || (m.x + "x" + m.y)
        screenTry(m.name, md ? md.w + "x" + md.h + "@" + md.hz.toFixed(2).replace(/\.?0+$/, "") : "preferred",
                  pos, String(scales[scaleIndex]), turn, screenOn)
        screenDirty = false
    }
    property int confirmLeft: 15
    onScreenStateChanged: confirmLeft = 15
    Timer {
        interval: 1000; repeat: true
        running: w.screenState === "confirm"
        onTriggered: {
            w.confirmLeft -= 1
            if (w.confirmLeft <= 0) w.screenUndo()
        }
    }

    // -- Sound -------------------------------------------------------------
    // One list, speakers first then microphones, so Up and Down walk both.
    readonly property var soundAll: outputs.concat(soundApps, inputs)
    property int soundSel: -1
    readonly property int soundIndex: soundAll.findIndex(d => d.id === soundSel)
    readonly property var soundPicked: soundIndex >= 0 ? soundAll[soundIndex] : null
    function soundHint(d) {
        const v = d.muted ? "muted" : Math.round(d.volume * 100) + "%"
        const m = btMode(d)
        const how = m === "music" ? "  for music" : m === "calls" ? "  for calls, mic on" : ""
        return (d.inUse ? "in use  " + v : d.app ? "playing  " + v : v) + how
    }
    // A headset that does both: "" for anything else.
    function btMode(d) { return d && d.bt ? (btAudio[d.bt.toUpperCase()] || "") : "" }
    // Five-point steps, like the volume keys.
    function soundStep(d, delta) {
        soundVolume(d.id, Math.max(0, Math.min(1, Math.round((d.volume + delta) * 20) / 20)))
    }
    function soundGo() {
        const d = soundPicked
        if (!d) return
        if (!d.inUse && !d.app) soundUse(d.id)
        else soundMute(d.id, !d.muted)
    }

    // -- Mouse -------------------------------------------------------------
    // Nine speeds, a quarter apart; each change is applied and kept at once.
    readonly property var speeds: ["slowest", "slower", "slow", "a little slow", "as it comes",
                                   "a little fast", "fast", "faster", "fastest"]
    readonly property int speedStep: Math.round((pointer.speed + 1) * 4)
    function speedBy(d) {
        const i = Math.max(0, Math.min(8, speedStep + d))
        if (i !== speedStep) pointerSet(i / 4 - 1, pointer.natural, pointer.tap)
    }

    // -- Keyboard: a held key repeats slow, normal or fast; each step applied
    // and kept at once.
    readonly property var repeats: ["slow", "normal", "fast"]
    readonly property int repeatIndex: Math.max(0, repeats.indexOf(keys.repeat))
    function repeatBy(d) {
        const i = Math.max(0, Math.min(2, repeatIndex + d))
        if (i !== repeatIndex) keysSet(repeats[i], !!keys.numlock)
    }

    // -- Power: how full the battery charges, full or kept lower so it lasts
    // more years when the laptop lives plugged in.
    readonly property var limits: [100, 80, 60]
    readonly property int limitIndex: Math.max(0, limits.indexOf(battery.limit))
    function limitBy(d) {
        if (!battery.limitable) return
        const i = Math.max(0, Math.min(2, limitIndex + d))
        if (i !== limitIndex) batteryLimitSet(limits[i])
    }
    // How long before it locks, turns the screen off and sleeps. A desktop has
    // no battery, so its one sleep is the plugged-in one. Up and Down pick the
    // row, Left and Right change it.
    readonly property var idleChoices: ({ lock: [1, 2, 3, 5, 10, 15, 30, 60, 0], off: [1, 2, 3, 5, 10, 15, 30, 60, 0],
                                          sleep: [5, 10, 15, 20, 30, 60, 120, 0], plugged: [15, 30, 60, 120, 0] })
    readonly property var powerRows: (battery.battery ? ["limit", "lock", "off", "sleep", "plugged"] : ["lock", "off", "plugged"])
    property int powerRow: 0
    readonly property string powerSel: powerRows[Math.max(0, Math.min(powerRows.length - 1, powerRow))]
    function idleText(m) {
        if (!m) return "never"
        return m < 60 ? m + " min" : m === 60 ? "an hour" : (m / 60) + " hours"
    }
    function idleBy(which, d) {
        if (idle.own || busy.length) return
        const c = idleChoices[which], now = idle[which]
        let i = c.indexOf(now)
        if (i < 0) i = now ? Math.max(0, c.findIndex(m => m && m >= now)) : c.length - 1
        const j = Math.max(0, Math.min(c.length - 1, i + d))
        if (c[j] !== now) idleSet(which, c[j])
    }
    function powerBy(d) {
        if (powerSel === "limit") limitBy(d)
        else idleBy(powerSel, d)
    }

    // -- Time: the time zone, found by typing part of its name, and whether
    // the hardware clock keeps local time for Windows on the same computer.
    property string zoneFilter: ""
    function zoneCity(z) { const p = z.split("/"); return p[p.length - 1].replace(/_/g, " ") }
    function zoneRegion(z) { const p = z.split("/"); return p.length > 1 ? p.slice(0, -1).join(" ").replace(/_/g, " ") : "" }
    readonly property var zoneMatches: {
        const f = zoneFilter.trim().toLowerCase().replace(/_/g, " ")
        if (!f.length) return []
        const has = zones.filter(z => z !== clock.zone && z.toLowerCase().replace(/_/g, " ").indexOf(f) >= 0)
        // A city that starts with what was typed comes before one that only holds it.
        const first = has.filter(z => zoneCity(z).toLowerCase().startsWith(f))
        return first.concat(has.filter(z => first.indexOf(z) < 0)).slice(0, 4)
    }
    // Default apps: what each kind is called here, the app set now, and the
    // next one either way (from none set, the first).
    readonly property var appKinds: ({ browser: "web", mail: "mail", files: "folders", pictures: "pictures", music: "music", video: "video", text: "text", pdf: "PDFs" })
    function appNow(d) {
        const a = (d.apps || []).find(x => x.id === d.current)
        return a ? a.name : d.current ? d.current.replace(/\.desktop$/, "") : "none set"
    }
    function appStep(d, by) {
        const list = d.apps || []
        if (!list.length || busy.length) return
        const i = list.findIndex(x => x.id === d.current)
        const next = i < 0 ? (by > 0 ? 0 : list.length - 1) : (i + by + list.length) % list.length
        if (list[next].id !== d.current) appDefault(d.kind, list[next].id)
    }
    function zonePick(z) {
        zoneSet(z)
        zoneFilter = ""
        zoneField.input.text = ""
    }

    // -- Look and Access ---------------------------------------------------
    // Each change is applied everywhere at once and kept.
    readonly property int fontIndex: Math.max(0, fontChoices.findIndex(f => f[0] === look.font))
    function fontBy(d) {
        const i = (fontIndex + d + fontChoices.length) % fontChoices.length
        lookSet("font", fontChoices[i][0])
    }
    function nearest(list, v) {
        let best = 0
        for (let i = 0; i < list.length; i++) if (Math.abs(list[i] - v) < Math.abs(list[best] - v)) best = i
        return best
    }
    function sizeBy(d) {
        const i = Math.max(0, Math.min(textSizes.length - 1, nearest(textSizes, look.size) + d))
        if (textSizes[i] !== look.size) lookSet("size", textSizes[i])
    }
    readonly property int seasonIndex: Math.max(0, seasonChoices.indexOf(look.season || "auto"))
    // The picked screen's own bar, hour and season (saved at once, no apply).
    readonly property var screenPref: selScreen ? (screenPrefs[selScreen.name] || {}) : ({})
    readonly property bool screenBarOn: screenPref.bar !== false
    readonly property bool screenReaperOn: screenPref.reaper !== false
    readonly property int screenTimeIndex: Math.max(0, timeChoices.indexOf(screenPref.time || "auto"))
    readonly property int screenSeasonIndex: Math.max(0, seasonChoices.indexOf(screenPref.season || "auto"))
    function screenPrefBy(key, d) {
        if (!selScreen) return
        const list = key === "time" ? timeChoices : seasonChoices
        const at = key === "time" ? screenTimeIndex : screenSeasonIndex
        lookSet("screen", [selScreen.name, key, list[(at + d + list.length) % list.length]])
    }
    function seasonBy(d) {
        const i = (seasonIndex + d + seasonChoices.length) % seasonChoices.length
        lookSet("season", seasonChoices[i])
    }
    function cursorBy(d) {
        const i = Math.max(0, Math.min(cursorSizes.length - 1, nearest(cursorSizes, look.cursor) + d))
        if (cursorSizes[i] !== look.cursor) lookSet("cursor", cursorSizes[i])
    }

    // -- Add-ons -----------------------------------------------------------
    property string addonSel: ""
    readonly property int addonIndex: addons.findIndex(a => a.name === addonSel)
    onAddonsChanged: if (addonIndex < 0 && addons.length) addonSel = addons[0].name
    function addonHint(a) {
        const has = (a.bar ? ["bar"] : []).concat(a.panel ? ["panel"] : []).join(" and ")
        return a.on ? has : "off"
    }

    // -- Printers ----------------------------------------------------------
    property string printerSel: ""
    readonly property int printerIndex: printers.findIndex(x => x.name === printerSel)
    onPrintersChanged: if (printerIndex < 0 && printers.length) printerSel = (printers.find(x => x.def) || printers[0]).name
    function printerHint(x) {
        const h = []
        if (x.def) h.push("yours")
        h.push(x.state === "paused" ? "paused" : x.state === "printing" ? "printing" : "ready")
        if (x.jobs > 0) h.push(x.jobs + " waiting")
        return h.join(", ")
    }

    // -- Keyboard ----------------------------------------------------------
    property int kbSel: 0
    property string layoutFilter: ""
    function layoutName(code) {
        for (const l of allLayouts) if (l[0] === code) return l[1]
        return code
    }
    readonly property var layoutMatches: {
        const f = layoutFilter.trim().toLowerCase()
        if (!f.length) return []
        return allLayouts.filter(l => layouts.indexOf(l[0]) < 0
            && (l[1].toLowerCase().indexOf(f) >= 0 || l[0] === f)).slice(0, 4)
    }
    function layoutAdd(code) {
        if (layouts.length >= 4 || layouts.indexOf(code) >= 0) return
        keyboardSet(layouts.concat([code]))
        layoutFilter = ""
        addField.input.text = ""
    }
    function layoutRemove(i) {
        if (layouts.length < 2) return
        keyboardSet(layouts.filter((_, j) => j !== i))
        kbSel = 0
    }
    function layoutFirst(i) {
        if (i <= 0) return
        const l = layouts.slice()
        const c = l.splice(i, 1)[0]
        keyboardSet([c].concat(l))
        kbSel = 0
    }

    // -- Keys --------------------------------------------------------------
    function move(d) {
        if (page === "wifi" && nets.length) {
            const i = Math.max(0, Math.min(nets.length - 1, wifiIndex + d))
            wifiSel = netKey(nets[i]); password = ""
        } else if (page === "bluetooth" && devices.length) {
            btSel = devices[Math.max(0, Math.min(devices.length - 1, btIndex + d))].mac
        } else if (page === "screens") {
            const s = shownScreens()
            const i = s.findIndex(m => m.name === screenSel)
            if (s.length) screenSel = s[Math.max(0, Math.min(s.length - 1, i + d))].name
        } else if (page === "sound" && soundAll.length) {
            soundSel = soundAll[Math.max(0, Math.min(soundAll.length - 1, soundIndex + d))].id
        } else if (page === "keyboard") {
            kbSel = Math.max(0, Math.min(layouts.length - 1, kbSel + d))
        } else if (page === "power") {
            powerRow = Math.max(0, Math.min(powerRows.length - 1, powerRow + d))
        } else if (page === "apps" && appsView === "start" && startups.length) {
            startRow = Math.max(0, Math.min(startups.length - 1, startRow + d))
        } else if (page === "apps" && defaults.length) {
            appRow = Math.max(0, Math.min(defaults.length - 1, appRow + d))
        } else if (page === "printers" && printers.length) {
            printerSel = printers[Math.max(0, Math.min(printers.length - 1, printerIndex + d))].name
        } else if (page === "addons" && addons.length) {
            addonSel = addons[Math.max(0, Math.min(addons.length - 1, addonIndex + d))].name
        }
    }
    function enter() {
        if (page === "wifi") wifiGo()
        else if (page === "bluetooth") btGo()
        else if (page === "screens") { if (screenState === "confirm") screenKeep(); else screenApply() }
        else if (page === "sound") soundGo()
        else if (page === "printers" && printerIndex >= 0 && !printers[printerIndex].def && !busy.length) printerDefault(printerSel)
        else if (page === "addons" && addonIndex >= 0) addonSet(addonSel, !addons[addonIndex].on)
        else if (page === "apps" && appsView === "start" && startups[startRow] && !busy.length) startupSet(startups[startRow].id, !startups[startRow].on)
        else if (page === "about") { if (updState === "some" || updState === "others") updateRun(); else if (updState !== "looking") updateCheck() }
    }
    focus: true
    Keys.onPressed: event => {
        const key = event.key
        if (key === Qt.Key_Escape && qr) qrClosed()
        else if (key === Qt.Key_Escape) closeRequested()
        else if (key === Qt.Key_Tab) page = pages[(pageNo + 1) % pages.length][0]
        else if (key === Qt.Key_Backtab) page = pages[(pageNo + pages.length - 1) % pages.length][0]
        else if (key === Qt.Key_Down) move(1)
        else if (key === Qt.Key_Up) move(-1)
        else if (key === Qt.Key_Return || key === Qt.Key_Enter) enter()
        // A page too long for the window, at the biggest text: Page Up and Down.
        else if ((key === Qt.Key_PageDown || key === Qt.Key_PageUp) && pageScroll.overflows)
            pageScroll.contentY = Math.max(0, Math.min(pageScroll.contentHeight - pageScroll.height,
                pageScroll.contentY + (key === Qt.Key_PageDown ? 1 : -1) * pageScroll.height * 0.8))
        else if (page === "mouse" && key === Qt.Key_Left) speedBy(-1)
        else if (page === "mouse" && key === Qt.Key_Right) speedBy(1)
        else if (page === "power" && key === Qt.Key_Left) powerBy(-1)
        else if (page === "power" && key === Qt.Key_Right) powerBy(1)
        else if (page === "look" && key === Qt.Key_Left) fontBy(-1)
        else if (page === "look" && key === Qt.Key_Right) fontBy(1)
        else if (page === "apps" && appsView === "open" && key === Qt.Key_Left && defaults[appRow]) appStep(defaults[appRow], -1)
        else if (page === "apps" && appsView === "open" && key === Qt.Key_Right && defaults[appRow]) appStep(defaults[appRow], 1)
        else if (page === "access" && key === Qt.Key_Left) sizeBy(-1)
        else if (page === "access" && key === Qt.Key_Right) sizeBy(1)
        else return
        event.accepted = true
    }

    transform: Translate { y: -Math.round((1 - w.reveal) * 8) * w.k }
    layer.enabled: reveal < 1
    layer.effect: DitherEffect { progress: w.reveal; cell: w.k; axis: Qt.point(0.5, 0.8) }

    // The frame, as the other panels draw it.
    PixelFrame { k: w.k; fill: w.ink; edge: w.edge }
    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds }

    // The pages, down the left.
    // Thirteen, packed edge to edge so the last stays clear of his hood.
    Column {
        x: 6 * w.k; y: 8 * w.k
        spacing: 0
        Repeater {
            model: w.pages
            Item {
                id: tab
                required property var modelData
                readonly property bool current: modelData[0] === w.page
                width: 72 * w.k; height: 9 * w.k
                PixelFrame { k: w.k; steps: [2, 1]; fill: tab.current ? w.well : (th.hovered ? "#18171c" : "transparent"); edge: tab.current ? w.seam : fill; lip: "transparent" }
                Rectangle {
                    x: 4 * w.k; y: 3 * w.k; width: 3 * w.k; height: 3 * w.k
                    color: tab.current ? w.ember : w.seam
                }
                Text {
                    x: 11 * w.k; anchors.verticalCenter: parent.verticalCenter
                    text: tab.modelData[1]
                    color: tab.current ? w.text1 : w.text2
                    // Capped so fourteen tabs still fit above him at the biggest text.
                    font.family: w.fontFamily; font.pixelSize: Math.min(Math.round(13 * w.fontScale), 8 * w.k); font.bold: w.fontBold && (tab.current)
                    renderType: Text.NativeRendering
                }
                HoverHandler { id: th; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: w.page = tab.modelData[0] }
            }
        }
    }

    // He watches: busy while something happens, curious while looking around,
    // glad when it worked, worried when it didn't, alert while a screen waits.
    ReaperSprite {
        x: 6 * w.k; y: (w.artH - 60 - 12) * w.k
        k: w.k
        dir: w.share + "/companion"
        meta: w.reaperMeta
        playing: w.animate
        mood: w.screenState === "confirm" ? "alert"
            : w.busy.length ? "working"
            : w.page === "about" && w.updState === "looking" ? "working"
            : w.page === "about" && w.updState === "some" ? "excited"
            : (w.wifiLooking || w.btLooking) ? "curious"
            : w.message.length ? (w.messageBad ? "concerned" : "excited")
            : "idle"
    }
    Rectangle { x: 4 * w.k; y: (w.artH - 14) * w.k; width: 76 * w.k; height: w.k; color: "#2f3641" }

    readonly property int tx: 86
    readonly property int tw: artW - tx - 8
    readonly property int cy: 26

    // The pages sit in here. At the usual text sizes each fits and nothing
    // moves; at the biggest the longer ones run past the bottom, so the wheel
    // (or a drag on the bar at the right) scrolls them, and the bar shows how far.
    Flickable {
        id: pageScroll
        objectName: "page-scroll"
        x: w.tx * w.k; y: w.cy * w.k
        width: w.tw * w.k; height: (w.artH - w.cy - 17) * w.k
        clip: overflows
        interactive: false
        boundsBehavior: Flickable.StopAtBounds
        readonly property real shownHeight: {
            let h = 0
            for (const c of contentItem.children)
                if (c.visible) h = Math.max(h, c.y + c.height)
            return h
        }
        readonly property bool overflows: shownHeight > height + w.k
        contentWidth: width
        contentHeight: Math.max(height, shownHeight + 3 * w.k)
        onOverflowsChanged: if (!overflows) contentY = 0
        WheelHandler {
            enabled: pageScroll.overflows
            onWheel: e => pageScroll.contentY = Math.max(0, Math.min(pageScroll.contentHeight - pageScroll.height,
                pageScroll.contentY - e.angleDelta.y / 120 * 24 * w.k))
        }
    }
    Rectangle {
        objectName: "page-scrollbar"
        visible: pageScroll.overflows
        x: (w.tx + w.tw + 3) * w.k; width: w.k
        y: pageScroll.y + pageScroll.contentY / pageScroll.contentHeight * pageScroll.height
        height: Math.max(6 * w.k, pageScroll.height * pageScroll.height / pageScroll.contentHeight)
        color: w.ember
    }

    component Label: Text {
        color: w.text2
        font.family: w.fontFamily; font.pixelSize: Math.round(13 * w.fontScale)
        renderType: Text.NativeRendering
        wrapMode: Text.WordWrap
        // Unless told otherwise, as wide as it reads but never past the page's
        // right edge, so the biggest text size wraps instead of running out.
        width: Math.min(implicitWidth, Math.max(40 * w.k, w.tw * w.k - x - (parent ? parent.x : 0)))
    }
    component LinkText: Text {
        id: lt
        signal clicked()
        property bool usable: true
        color: !usable ? w.text3 : lh.hovered ? w.text1 : w.ochre
        font.family: w.fontFamily; font.pixelSize: Math.round(12 * w.fontScale); font.underline: lh.hovered && usable
        renderType: Text.NativeRendering
        HoverHandler { id: lh; cursorShape: lt.usable ? Qt.PointingHandCursor : Qt.ArrowCursor }
        TapHandler { enabled: lt.usable; onTapped: lt.clicked() }
    }
    // An on/off switch drawn in pixels: a slot, a knob, the word.
    component Toggle: Item {
        id: tg
        property bool on
        signal toggled()
        width: 34 * w.k; height: 10 * w.k
        Rectangle {
            width: 16 * w.k; height: 8 * w.k; y: w.k
            color: "transparent"
            PixelFrame { k: w.k; steps: [1]; fill: tg.on ? "#5a2a1d" : w.well; edge: tg.on ? w.ember : w.seam; lip: "transparent" }
            Rectangle {
                x: (tg.on ? 9 : 2) * w.k; y: 2 * w.k; width: 5 * w.k; height: 4 * w.k
                color: tg.on ? w.ember : w.text3
                Behavior on x { NumberAnimation { duration: 90 } }
            }
        }
        Text {
            x: 19 * w.k; anchors.verticalCenter: parent.verticalCenter
            text: tg.on ? "on" : "off"
            color: tg.on ? w.text1 : w.text3
            font.family: w.fontFamily; font.pixelSize: Math.round(12 * w.fontScale); font.bold: w.fontBold
            renderType: Text.NativeRendering
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: tg.toggled() }
    }
    // A row of a list: an ember marks the one picked; its actions open under it.
    component Row2: Item {
        id: r
        property string name
        property string hint
        property bool current
        property bool strong
        property int bars: -1                  // Wi-Fi strength, 0-4
        default property alias extra: more.data
        property int extraRows: 0
        signal picked()
        width: w.tw * w.k
        height: (17 + (current ? extraRows : 0)) * w.k
        PixelFrame { k: w.k; steps: [2, 1]; fill: r.current ? w.well : (rh.hovered ? "#18171c" : "transparent"); edge: r.current ? w.seam : fill; lip: "transparent" }
        Rectangle {
            x: 4 * w.k; y: 7 * w.k; width: 3 * w.k; height: 3 * w.k
            color: r.current || r.strong ? w.ember : w.seam
            visible: r.bars < 0
        }
        // Signal: four steps of a little stair.
        Repeater {
            model: r.bars >= 0 ? 4 : 0
            Rectangle {
                required property int index
                x: (3 + index * 2) * w.k; y: (12 - (index + 1) * 2) * w.k
                width: w.k; height: (index + 1) * 2 * w.k
                color: index < r.bars ? (r.strong ? w.ember : w.text2) : w.seam
            }
        }
        Text {
            x: 13 * w.k; y: 4 * w.k
            // Room for the hint on the right, however long it runs.
            width: Math.min(parent.width - 80 * w.k, parent.width - rhint.implicitWidth - 24 * w.k); elide: Text.ElideRight
            text: r.name
            color: r.current || r.strong ? w.text1 : w.text2
            font.family: w.fontFamily; font.pixelSize: Math.round(14 * w.fontScale); font.bold: w.fontBold && (r.current || r.strong)
            renderType: Text.NativeRendering
        }
        Text {
            id: rhint
            anchors.right: parent.right; anchors.rightMargin: 5 * w.k
            y: 5 * w.k
            text: r.hint
            color: r.strong ? w.ochre : w.text3
            font.family: w.fontFamily; font.pixelSize: Math.round(11 * w.fontScale)
            renderType: Text.NativeRendering
        }
        HoverHandler { id: rh; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: r.picked() }
        Item { id: more; x: 13 * w.k; y: 17 * w.k; width: parent.width - 18 * w.k; height: r.extraRows * w.k; visible: r.current }
    }
    // A field you type into.
    component Field: Item {
        id: f
        property string label
        property alias text: input.text
        property bool secret: false
        property bool takeFocus: false
        property Item next: null               // where Tab goes, instead of the next page
        readonly property alias input: input
        signal edited(string text)
        signal accepted()
        onTakeFocusChanged: if (takeFocus) Qt.callLater(() => input.forceActiveFocus())
        Component.onCompleted: if (takeFocus) Qt.callLater(() => input.forceActiveFocus())
        width: 110 * w.k
        height: 13 * w.k
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            PixelFrame { k: w.k; steps: [2, 1]; fill: w.ink; edge: input.activeFocus ? "#8f3c29" : w.seam; lip: "transparent" }
            Text {
                x: 4 * w.k; anchors.verticalCenter: parent.verticalCenter
                visible: !input.text.length
                text: f.label
                color: w.text3
                font.family: w.fontFamily; font.pixelSize: Math.round(12 * w.fontScale)
                renderType: Text.NativeRendering
            }
            TextInput {
                id: input
                x: 4 * w.k; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 8 * w.k
                clip: true
                color: w.text1
                selectionColor: "#8f3c29"
                echoMode: f.secret ? TextInput.Password : TextInput.Normal
                passwordCharacter: "*"
                font.family: w.fontFamily; font.pixelSize: Math.round(13 * w.fontScale); font.bold: w.fontBold
                renderType: Text.NativeRendering
                cursorDelegate: Rectangle { width: 2 * w.k; color: "#e8803f"; visible: input.activeFocus }
                onTextChanged: f.edited(text)
                Keys.onReturnPressed: f.accepted()
                Keys.onEnterPressed: f.accepted()
                Keys.onEscapePressed: event => { keySink.forceActiveFocus(); event.accepted = true }
                Keys.onTabPressed: event => { if (f.next) { f.next.input.forceActiveFocus(); event.accepted = true } else event.accepted = false }
            }
            TapHandler { onTapped: input.forceActiveFocus() }
        }
    }
    component Stepper: Item {
        id: st
        property string label
        property string text
        property bool usable: true
        property bool chosen: false
        signal step(int d)
        width: w.tw * w.k; height: Math.max(13 * w.k, Math.round(13 * w.fontScale) + 6)
        opacity: usable ? 1 : 0.45
        // The label's room grows with bigger text, so "screen off" never runs under the box.
        readonly property real labelW: Math.round(52 * w.k * Math.max(1, w.fontScale))
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: st.labelW - 3 * w.k; elide: Text.ElideRight
            text: st.label; color: st.chosen ? w.text1 : w.text3
            font.family: w.fontFamily; font.pixelSize: Math.round(12 * w.fontScale)
            renderType: Text.NativeRendering
        }
        Rectangle {
            x: st.labelW; width: parent.width - st.labelW; height: parent.height
            color: "transparent"
            PixelFrame { k: w.k; steps: [2, 1]; fill: w.well; edge: w.seam; lip: "transparent" }
            Text {
                x: 4 * w.k; anchors.verticalCenter: parent.verticalCenter
                text: "<"; color: sl.hovered && st.usable ? w.text1 : w.ochre
                font.family: w.fontFamily; font.pixelSize: Math.round(13 * w.fontScale); font.bold: w.fontBold
                renderType: Text.NativeRendering
                HoverHandler { id: sl; cursorShape: Qt.PointingHandCursor }
                TapHandler { enabled: st.usable; onTapped: st.step(-1) }
            }
            Text {
                anchors.centerIn: parent
                text: st.text; color: w.text1
                font.family: w.fontFamily; font.pixelSize: Math.round(13 * w.fontScale); font.bold: w.fontBold
                renderType: Text.NativeRendering
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 4 * w.k
                anchors.verticalCenter: parent.verticalCenter
                text: ">"; color: sr.hovered && st.usable ? w.text1 : w.ochre
                font.family: w.fontFamily; font.pixelSize: Math.round(13 * w.fontScale); font.bold: w.fontBold
                renderType: Text.NativeRendering
                HoverHandler { id: sr; cursorShape: Qt.PointingHandCursor }
                TapHandler { enabled: st.usable; onTapped: st.step(1) }
            }
        }
    }

    // The page's name, and its switch.
    Text {
        x: w.tx * w.k; y: 9 * w.k
        text: w.pages[Math.max(0, w.pageNo)][1]
        color: w.text1
        font.family: w.titleFamily; font.pixelSize: Math.round(18 * w.titleScale); font.bold: w.fontBold && (w.titleFamily === w.fontFamily)
        renderType: Text.NativeRendering
    }
    Row {
        x: (w.tx + 84) * w.k; y: 10 * w.k
        spacing: 10 * w.k
        Toggle {
            visible: w.page === "wifi" && w.wifiRadio !== "none"
            on: w.wifiRadio === "on"
            onToggled: w.wifiRadioSet(!on)
        }
        Toggle {
            visible: w.page === "bluetooth" && w.btPower !== "none"
            on: w.btPower === "on"
            onToggled: w.btPowerSet(!on)
        }
        LinkText {
            y: w.k
            visible: w.page === "wifi" && w.wifiRadio === "on" && !w.qr
            usable: !w.wifiLooking
            text: w.wifiLooking ? "looking..." : "look again"
            onClicked: w.wifiScan()
        }
        LinkText {
            y: w.k
            objectName: "hotspot-share"
            visible: w.page === "wifi" && w.hotspotOn && !w.qr
            text: "share the hotspot"
            onClicked: w.hotspotShare()
        }
        LinkText {
            y: w.k
            objectName: "apps-view"
            visible: w.page === "apps"
            text: w.appsView === "open" ? "what starts when you sign in" : "what opens your files"
            onClicked: { w.appsView = w.appsView === "open" ? "start" : "open"; startField.input.text = "" }
        }
        LinkText {
            y: w.k
            visible: w.page === "bluetooth" && w.btPower === "on"
            usable: !w.btLooking
            text: w.btLooking ? "looking nearby..." : "find new devices"
            onClicked: w.btScan()
        }
    }

    // -- Wi-Fi page ----------------------------------------------------------
    Item {
        parent: pageScroll.contentItem
        width: w.tw * w.k; height: (w.artH - w.cy - 20) * w.k
        visible: w.page === "wifi" && !w.qr
        Label {
            width: parent.width
            id: wifiNote
            visible: w.wifiRadio !== "on" || !w.hasWifiNets
            text: w.wifiRadio === "none" ? "This computer has no Wi-Fi."
                : w.wifiRadio === "off" ? "Wi-Fi is off. Switch it on to see the networks near you."
                : w.wifiLooking ? "Looking for networks..." : "No networks in reach. Look again in a moment."
        }
        ListView {
            id: netList
            // VPNs show under the note when there are no networks to list.
            width: parent.width
            y: wifiNote.visible ? wifiNote.height + 8 * w.k : 0
            height: parent.height - y
            visible: w.wifiRadio === "on" || w.hasVpnRows
            clip: true
            spacing: w.k
            boundsBehavior: Flickable.StopAtBounds
            model: w.page === "wifi" ? w.nets : []
            currentIndex: w.wifiIndex
            highlightFollowsCurrentItem: false
            onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
            delegate: Row2 {
                required property var modelData
                name: modelData.name
                hint: w.wifiHint(modelData)
                readonly property bool isVpn: !!(modelData.vpn || modelData.vpnFile)
                bars: isVpn ? -1 : Math.min(4, Math.round(modelData.signal / 25))
                strong: modelData.inUse || !!modelData.active
                current: w.netKey(modelData) === w.wifiSel
                extraRows: isVpn ? 13 : 16
                onPicked: { if (w.wifiSel !== w.netKey(modelData)) w.password = ""; w.wifiSel = w.netKey(modelData) }
                Row {
                    spacing: 10 * w.k
                    y: w.k
                    Field {
                        id: pf
                        visible: !!modelData.locked && !modelData.saved && !modelData.inUse && !modelData.enterprise
                        label: "password"
                        secret: true
                        text: w.password
                        takeFocus: w.netKey(modelData) === w.wifiSel && w.passFocus
                        onEdited: t => w.password = t
                        onAccepted: w.wifiGo()
                    }
                    LinkText {
                        y: 2 * w.k
                        visible: !isVpn && !modelData.inUse && !(modelData.enterprise && !modelData.saved)
                        usable: !w.busy.length
                        text: "connect"
                        onClicked: w.wifiGo()
                    }
                    LinkText {
                        y: 2 * w.k
                        visible: !isVpn && modelData.enterprise && !modelData.saved
                        text: "needs a user name too: set it up"
                        onClicked: w.wifiTerminal()
                    }
                    LinkText {
                        y: 2 * w.k
                        visible: !isVpn && modelData.inUse
                        usable: !w.busy.length
                        text: "disconnect"
                        onClicked: w.wifiLeave(modelData.name)
                    }
                    LinkText {
                        y: 2 * w.k
                        visible: !isVpn && modelData.saved
                        usable: !w.busy.length
                        text: "forget"
                        onClicked: w.wifiForget(modelData.name)
                    }
                    LinkText {
                        y: 2 * w.k
                        objectName: "wifi-share-" + modelData.name
                        visible: !isVpn && modelData.saved && !modelData.enterprise
                        text: "share"
                        onClicked: w.wifiShare(modelData.name)
                    }
                    LinkText {
                        y: 2 * w.k
                        visible: !!modelData.vpn
                        usable: !w.busy.length
                        text: modelData.active ? "switch off" : "switch on"
                        onClicked: modelData.active ? w.vpnDown(modelData.name) : w.vpnUp(modelData.name)
                    }
                    LinkText {
                        y: 2 * w.k
                        visible: !!modelData.vpn
                        usable: !w.busy.length
                        text: "forget"
                        onClicked: w.vpnForget(modelData.name)
                    }
                    LinkText {
                        y: 2 * w.k
                        visible: !!modelData.vpnFile
                        usable: !w.busy.length
                        text: "add this VPN"
                        onClicked: w.vpnAdd(modelData.path)
                    }
                }
            }
            WheelHandler { onWheel: e => netList.flick(0, e.angleDelta.y * 6) }
        }
    }
    // The code to join a network, light on dark like paper, with the quiet
    // edge of four modules a camera needs. Each module is whole pixels.
    Item {
        objectName: "wifi-code"
        parent: pageScroll.contentItem
        width: w.tw * w.k; height: (w.artH - w.cy - 20) * w.k
        visible: w.page === "wifi" && !!w.qr
        readonly property int n: w.qr ? w.qr.rows.length : 0
        readonly property int mod: n ? Math.max(1, Math.floor(Math.min(height, width * 0.55) / (n + 8))) : 1
        Canvas {
            id: qrCanvas
            objectName: "wifi-code-image"
            width: (parent.n + 8) * parent.mod; height: width
            renderStrategy: Canvas.Cooperative
            onPaint: {
                const c = getContext("2d"), m = parent.mod
                c.fillStyle = w.text1
                c.fillRect(0, 0, width, height)
                if (!w.qr) return
                c.fillStyle = w.ink
                w.qr.rows.forEach((row, r) => {
                    for (let i = 0; i < row.length; i++)
                        if (row[i] === "1") c.fillRect((i + 4) * m, (r + 4) * m, m, m)
                })
            }
            Connections { target: w; function onQrChanged() { qrCanvas.requestPaint() } }
            onWidthChanged: requestPaint()
        }
        Column {
            x: qrCanvas.width + 10 * w.k
            width: parent.width - x
            spacing: 6 * w.k
            Text {
                width: parent.width
                text: w.qr ? w.qr.name : ""
                color: w.text1
                font.family: w.fontFamily; font.pixelSize: Math.round(14 * w.fontScale)
                renderType: Text.NativeRendering
                elide: Text.ElideRight
            }
            Label {
                width: parent.width
                text: "Point a phone's camera at the code to join without typing the password."
            }
            LinkText {
                objectName: "wifi-code-back"
                text: "back to the networks"
                onClicked: w.qrClosed()
            }
        }
    }

    // Asking for the password puts the cursor in its box, and keeps it there
    // when the list is read again.
    property bool passFocus: false
    function askPassword() { passFocus = false; passFocus = true }
    onWifiSelChanged: passFocus = false
    // While you type a password the window doesn't read the list again.
    readonly property bool editing: password.length > 0 || passFocus || pwOpen

    // -- Bluetooth page ------------------------------------------------------
    Item {
        parent: pageScroll.contentItem
        width: w.tw * w.k; height: (w.artH - w.cy - 20) * w.k
        visible: w.page === "bluetooth"
        Label {
            width: parent.width
            visible: w.btPower !== "on" || !w.devices.length
            text: w.btPower === "none" ? "This computer has no Bluetooth."
                : w.btPower === "off" ? "Bluetooth is off."
                : w.btLooking ? "Looking for devices nearby. Put yours in pairing mode."
                : "Nothing paired yet. Put a device in pairing mode, then find new devices."
        }
        ListView {
            id: btList
            anchors.fill: parent
            visible: w.btPower === "on"
            clip: true
            spacing: w.k
            boundsBehavior: Flickable.StopAtBounds
            model: w.page === "bluetooth" ? w.devices : []
            currentIndex: w.btIndex
            highlightFollowsCurrentItem: false
            onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
            delegate: Row2 {
                required property var modelData
                name: modelData.name
                hint: w.btHint(modelData)
                strong: modelData.connected
                current: modelData.mac === w.btSel
                extraRows: 13
                onPicked: w.btSel = modelData.mac
                Row {
                    spacing: 10 * w.k
                    LinkText {
                        visible: !modelData.paired
                        usable: !w.busy.length
                        text: "pair"
                        onClicked: w.btPair(modelData.mac)
                    }
                    LinkText {
                        visible: modelData.paired && !modelData.connected
                        usable: !w.busy.length
                        text: "connect"
                        onClicked: w.btConnect(modelData.mac)
                    }
                    LinkText {
                        visible: modelData.connected
                        usable: !w.busy.length
                        text: "disconnect"
                        onClicked: w.btDisconnect(modelData.mac)
                    }
                    LinkText {
                        visible: modelData.paired
                        usable: !w.busy.length
                        text: "forget"
                        onClicked: w.btForget(modelData.mac)
                    }
                }
            }
            WheelHandler { onWheel: e => btList.flick(0, e.angleDelta.y * 6) }
        }
    }

    // -- Screens page --------------------------------------------------------
    Item {
        id: scr
        parent: pageScroll.contentItem
        width: w.tw * w.k; height: (w.artH - w.cy - 20) * w.k
        visible: w.page === "screens"
        Label {
            width: parent.width
            visible: !w.monitors.length
            text: "Asking Hyprland about your screens..."
        }
        // How the screens sit, drawn small. Click one to change it.
        Item {
            id: map
            // Big text makes the rows below taller; the drawing gives up the room.
            readonly property int grow: Math.max(0, Math.round(13 * w.fontScale) + 6 - 13 * w.k)
            width: parent.width; height: Math.max(24 * w.k, 52 * w.k - 6 * grow)
            visible: w.monitors.length > 0
            PixelFrame { k: w.k; steps: [2, 1]; fill: w.well; edge: w.seam; lip: "transparent" }
            readonly property var shown: w.monitors.filter(m => !m.disabled)
            readonly property var box: {
                let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
                for (const m of shown) {
                    const s = m.scale || 1
                    const rot = (m.transform || 0) % 2 === 1
                    const mw = (rot ? m.height : m.width) / s, mh = (rot ? m.width : m.height) / s
                    x0 = Math.min(x0, m.x); y0 = Math.min(y0, m.y)
                    x1 = Math.max(x1, m.x + mw); y1 = Math.max(y1, m.y + mh)
                }
                return shown.length ? { x: x0, y: y0, w: x1 - x0, h: y1 - y0 } : { x: 0, y: 0, w: 1, h: 1 }
            }
            readonly property real f: Math.min((width - 12 * w.k) / box.w, (height - 10 * w.k) / box.h)
            Repeater {
                model: w.page === "screens" ? map.shown : []
                Rectangle {
                    id: mon
                    required property var modelData
                    readonly property bool rot: (modelData.transform || 0) % 2 === 1
                    readonly property real mw: (rot ? modelData.height : modelData.width) / (modelData.scale || 1)
                    readonly property real mh: (rot ? modelData.width : modelData.height) / (modelData.scale || 1)
                    readonly property bool current: modelData.name === w.screenSel
                    x: Math.round(((map.width - map.box.w * map.f) / 2 + (modelData.x - map.box.x) * map.f) / w.k) * w.k
                    y: Math.round(((map.height - map.box.h * map.f) / 2 + (modelData.y - map.box.y) * map.f) / w.k) * w.k
                    width: Math.max(8 * w.k, Math.round(mw * map.f / w.k) * w.k - w.k)
                    height: Math.max(6 * w.k, Math.round(mh * map.f / w.k) * w.k - w.k)
                    color: "transparent"
                    PixelFrame { k: w.k; steps: [1]; fill: parent.current ? "#3a2219" : "#24262d"; edge: parent.current ? w.ember : w.seam; lip: "transparent" }
                    Text {
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - 2 * w.k); elide: Text.ElideRight
                        text: mon.modelData.name
                        color: mon.current ? w.text1 : w.text2
                        font.family: w.fontFamily; font.pixelSize: Math.round(11 * w.fontScale); font.bold: w.fontBold && (mon.current)
                        renderType: Text.NativeRendering
                    }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: w.screenSel = mon.modelData.name }
                }
            }
        }
        Column {
            y: map.height + 4 * w.k
            spacing: 3 * w.k
            visible: w.selScreen !== null
            Text {
                width: scr.width; elide: Text.ElideRight
                text: w.selScreen ? w.selScreen.name + (w.selScreen.description ? "  " + w.selScreen.description : "") : ""
                color: w.text2
                font.family: w.fontFamily; font.pixelSize: Math.round(11 * w.fontScale)
                renderType: Text.NativeRendering
            }
            Stepper {
                label: "size"
                usable: w.screenOn && w.modes.length > 1
                text: w.modeText(w.modes[w.modeIndex])
                onStep: d => { w.modeIndex = (w.modeIndex + d + w.modes.length) % w.modes.length; w.screenDirty = true }
            }
            Stepper {
                label: "zoom"
                usable: w.screenOn
                text: Math.round(w.scales[w.scaleIndex] * 100) + "%"
                onStep: d => { w.scaleIndex = Math.max(0, Math.min(w.scales.length - 1, w.scaleIndex + d)); w.screenDirty = true }
            }
            Stepper {
                label: "turn"
                usable: w.screenOn
                text: w.turns[w.turn]
                onStep: d => { w.turn = (w.turn + d + 4) % 4; w.screenDirty = true }
            }
            Stepper {
                label: "place"
                visible: w.monitors.length > 1
                usable: w.screenOn
                text: w.place[0]
                onStep: d => { w.placeIndex = (w.placeIndex + d + w.places.length) % w.places.length; w.screenDirty = true }
            }
            // A Flow, so at the biggest text "keep" and "go back" drop under
            // the question instead of past the window.
            Flow {
                width: w.tw * w.k
                spacing: 12 * w.k
                Toggle {
                    visible: w.monitors.length > 1
                    on: w.screenOn
                    onToggled: {
                        // Never switch off the last screen that's on.
                        if (on && w.monitors.filter(m => !m.disabled).length < 2) return
                        w.screenOn = !on; w.screenDirty = true
                    }
                }
                // Only once something's changed: a greyed "apply" at the head of
                // the row read as a label for the switches after it.
                LinkText {
                    y: w.k
                    visible: w.screenState === "" && w.screenDirty
                    usable: !w.busy.length
                    text: "apply"
                    onClicked: w.screenApply()
                }
                LinkText {
                    y: w.k
                    visible: w.screenState === "" && w.screenDirty
                    text: "reset"
                    onClicked: w.screenReset()
                }
                Text {
                    y: w.k
                    visible: w.screenState === "confirm"
                    text: "Keep these? Going back in " + w.confirmLeft + "s"
                    color: w.text1
                    font.family: w.fontFamily; font.pixelSize: Math.round(12 * w.fontScale); font.bold: w.fontBold
                    renderType: Text.NativeRendering
                }
                LinkText {
                    y: w.k
                    visible: w.screenState === "confirm"
                    text: "keep"
                    onClicked: w.screenKeep()
                }
                LinkText {
                    y: w.k
                    visible: w.screenState === "confirm"
                    text: "go back"
                    onClicked: w.screenUndo()
                }
                // This screen's own bar: saved as soon as you change it, like the hour and season below.
                Text {
                    y: w.k
                    visible: w.screenState === ""
                    text: "its bar"; color: w.text3
                    font.family: w.fontFamily; font.pixelSize: Math.round(12 * w.fontScale)
                    renderType: Text.NativeRendering
                }
                Toggle {
                    objectName: "screen-bar-toggle"
                    visible: w.screenState === ""
                    on: w.screenBarOn
                    onToggled: if (w.selScreen) w.lookSet("screen", [w.selScreen.name, "bar", !on])
                }
                // With two screens he can keep to one; the hill and sky stay on both.
                Text {
                    y: w.k
                    visible: w.screenState === ""
                    text: "the reaper here"; color: w.text3
                    font.family: w.fontFamily; font.pixelSize: Math.round(12 * w.fontScale)
                    renderType: Text.NativeRendering
                }
                Toggle {
                    objectName: "screen-reaper-toggle"
                    visible: w.screenState === ""
                    on: w.screenReaperOn
                    onToggled: if (w.selScreen) w.lookSet("screen", [w.selScreen.name, "reaper", !on])
                }
            }
            Stepper {
                objectName: "screen-time"
                label: "hour"
                text: w.screenTimeIndex === 0 ? "follows the clock" : "always " + w.timeChoices[w.screenTimeIndex]
                onStep: d => w.screenPrefBy("time", d)
            }
            Stepper {
                objectName: "screen-season"
                label: "season"
                text: w.screenSeasonIndex === 0 ? "like the rest" : w.seasonChoices[w.screenSeasonIndex]
                onStep: d => w.screenPrefBy("season", d)
            }
        }
    }

    // -- Sound page ----------------------------------------------------------
    // Where the sound goes and where it's heard from. The one in use has the
    // ember; pick another and "use this" moves everything playing onto it.
    component SoundRow: Row2 {
        id: sr
        required property var modelData
        name: modelData.name
        hint: w.soundHint(modelData)
        strong: modelData.inUse
        current: modelData.id === w.soundSel
        extraRows: 13
        onPicked: w.soundSel = modelData.id
        Row {
            spacing: 10 * w.k
            LinkText { visible: !sr.modelData.inUse && !sr.modelData.app; text: "use this"; onClicked: w.soundUse(sr.modelData.id) }
            LinkText { text: "quieter"; usable: sr.modelData.volume > 0; onClicked: w.soundStep(sr.modelData, -0.05) }
            LinkText { text: "louder"; usable: sr.modelData.volume < 1; onClicked: w.soundStep(sr.modelData, 0.05) }
            LinkText { text: sr.modelData.muted ? "unmute" : "mute"; onClicked: w.soundMute(sr.modelData.id, !sr.modelData.muted) }
            LinkText {
                objectName: "bt-mode"
                readonly property string mode: w.btMode(sr.modelData)
                visible: mode !== ""
                text: mode === "music" ? "for calls" : "for music"
                onClicked: w.soundBtMode(sr.modelData.bt, mode === "music" ? "calls" : "music")
            }
        }
    }
    Item {
        objectName: "sound-page"
        parent: pageScroll.contentItem
        width: w.tw * w.k; height: (w.artH - w.cy - 20) * w.k
        visible: w.page === "sound"
        Flickable {
            id: soundFlick
            anchors.fill: parent
            clip: true
            contentHeight: soundCol.height
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: soundCol
                spacing: w.k
                Label { text: "Speakers and headphones"; color: w.text3; font.pixelSize: Math.round(12 * w.fontScale) }
                Label { visible: !w.outputs.length; text: "Nothing to play sound on."; width: w.tw * w.k }
                Repeater { model: w.page === "sound" ? w.outputs : []; SoundRow {} }
                // Each app that's playing, with its own volume: the browser
                // quieter than the game, without touching the speakers.
                Item { visible: w.soundApps.length > 0; width: 1; height: 4 * w.k }
                Label { visible: w.soundApps.length > 0; text: "Playing now"; color: w.text3; font.pixelSize: Math.round(12 * w.fontScale) }
                Repeater { model: w.page === "sound" ? w.soundApps : []; SoundRow {} }
                Item { width: 1; height: 4 * w.k }
                Label { text: "Microphones"; color: w.text3; font.pixelSize: Math.round(12 * w.fontScale) }
                Label { visible: !w.inputs.length; text: "No microphone found."; width: w.tw * w.k }
                Repeater { model: w.page === "sound" ? w.inputs : []; SoundRow {} }
                Item { visible: w.voice !== "none"; width: 1; height: 3 * w.k }
                Row {
                    visible: w.voice !== "none"
                    spacing: 8 * w.k
                    Toggle {
                        objectName: "voice-toggle"
                        on: w.voice === "on"
                        onToggled: if (!w.busy.length) w.voiceSet(w.voice !== "on")
                    }
                    Label { text: "clean up my voice: keyboard, fans and echo taken out" }
                }
            }
            WheelHandler { onWheel: e => soundFlick.flick(0, e.angleDelta.y * 6) }
        }
    }

    // -- Mouse page ----------------------------------------------------------
    Column {
        objectName: "mouse-page"
        parent: pageScroll.contentItem
        width: w.tw * w.k
        spacing: 5 * w.k
        visible: w.page === "mouse"
        Stepper {
            label: "speed"
            text: w.speeds[Math.max(0, Math.min(8, w.speedStep))]
            usable: !w.busy.length
            onStep: d => w.speedBy(d)
        }
        Label { text: "Left and Right change it too."; color: w.text3; font.pixelSize: Math.round(12 * w.fontScale) }
        Row {
            spacing: 8 * w.k
            Toggle {
                objectName: "hide-toggle"
                on: !!w.pointer.hide
                onToggled: w.pointerHideSet(!w.pointer.hide)
            }
            Label { text: "hide the pointer while you type" }
        }
        Item { width: 1; height: 3 * w.k }
        Label { text: "Touchpad"; color: w.text3; font.pixelSize: Math.round(12 * w.fontScale) }
        Label {
            visible: !w.pointer.touchpad
            width: w.tw * w.k
            text: "No touchpad on this computer. These apply if you plug one in."
        }
        Row {
            spacing: 8 * w.k
            visible: !!w.pointer.touchpad
            Toggle {
                objectName: "pad-toggle"
                on: w.pointer.enabled !== false
                onToggled: w.touchpadSet(w.pointer.enabled === false)
            }
            Label { text: "use the touchpad (it comes back when you sign in)" }
        }
        Row {
            spacing: 8 * w.k
            Toggle {
                objectName: "natural-toggle"
                on: w.pointer.natural
                onToggled: w.pointerSet(w.pointer.speed, !w.pointer.natural, w.pointer.tap)
            }
            Label { text: "natural scrolling: the page follows your fingers" }
        }
        Row {
            spacing: 8 * w.k
            Toggle {
                objectName: "tap-toggle"
                on: w.pointer.tap
                onToggled: w.pointerSet(w.pointer.speed, w.pointer.natural, !w.pointer.tap)
            }
            Label { text: "tap to click" }
        }
        Label {
            width: w.tw * w.k
            color: w.text3
            text: "Swipe with three or four fingers for workspaces and windows, pinch with three to zoom. Super+/ lists every gesture."
        }
    }

    // -- Keyboard page -------------------------------------------------------
    Item {
        parent: pageScroll.contentItem
        width: w.tw * w.k; height: (w.artH - w.cy - 20) * w.k
        visible: w.page === "keyboard"
        Column {
            spacing: w.k
            Repeater {
                model: w.page === "keyboard" ? w.layouts : []
                Row2 {
                    required property var modelData
                    required property int index
                    name: w.layoutName(modelData)
                    hint: index === 0 ? "first" : modelData
                    strong: index === 0
                    current: index === w.kbSel
                    extraRows: w.layouts.length > 1 ? 13 : 0
                    onPicked: w.kbSel = index
                    Row {
                        spacing: 10 * w.k
                        LinkText { visible: index > 0; text: "make it first"; onClicked: w.layoutFirst(index) }
                        LinkText { visible: w.layouts.length > 1; text: "remove"; onClicked: w.layoutRemove(index) }
                    }
                }
            }
            Item { width: 1; height: 3 * w.k }
            Label {
                width: w.tw * w.k
                visible: w.layouts.length > 1
                text: "Alt+Shift switches between them."
            }
            Row {
                spacing: 8 * w.k
                visible: w.layouts.length < 4
                Field {
                    id: addField
                    width: 120 * w.k
                    label: "add a layout..."
                    onEdited: t => w.layoutFilter = t
                    onAccepted: if (w.layoutMatches.length) w.layoutAdd(w.layoutMatches[0][0])
                }
                Field {
                    width: 110 * w.k
                    label: "try typing here"
                }
            }
            Repeater {
                model: w.layoutMatches
                Row2 {
                    required property var modelData
                    name: modelData[1]
                    hint: modelData[0]
                    onPicked: w.layoutAdd(modelData[0])
                }
            }
            Label {
                width: w.tw * w.k
                visible: w.layoutFilter.trim().length > 0 && !w.layoutMatches.length
                text: "No layout called that."
            }
            // Typing, out of the way while a layout is being looked for.
            Item { visible: !w.layoutFilter.trim().length; width: 1; height: 4 * w.k }
            Stepper {
                objectName: "repeat-stepper"
                visible: !w.layoutFilter.trim().length
                label: "held key"
                text: ({ slow: "repeats slowly", normal: "repeats as usual", fast: "repeats quickly" })[w.repeats[w.repeatIndex]]
                usable: !w.busy.length
                onStep: d => w.repeatBy(d)
            }
            Row {
                visible: !w.layoutFilter.trim().length
                spacing: 8 * w.k
                Toggle {
                    objectName: "numlock-toggle"
                    on: !!w.keys.numlock
                    onToggled: w.keysSet(w.repeats[w.repeatIndex], !w.keys.numlock)
                }
                Label { text: "Num Lock on when you sign in" }
            }
        }
    }

    // -- Power page ----------------------------------------------------------
    Column {
        objectName: "power-page"
        parent: pageScroll.contentItem
        width: w.tw * w.k
        spacing: 5 * w.k
        visible: w.page === "power"
        Label {
            visible: !w.battery.battery
            width: w.tw * w.k
            text: "No battery in this computer."
        }
        Stepper {
            objectName: "limit-stepper"
            visible: w.battery.battery
            chosen: w.powerSel === "limit"
            label: "charge to"
            text: ({ 100: "full", 80: "80%, lasts longer", 60: "60%, always plugged in" })[w.limits[w.limitIndex]]
            usable: w.battery.limitable && !w.busy.length
            onStep: d => w.limitBy(d)
        }
        Label {
            visible: w.battery.battery
            width: w.tw * w.k
            color: w.text3
            font.pixelSize: Math.round(12 * w.fontScale)
            text: !w.battery.limitable ? "This laptop doesn't let its charge be limited."
                : "A battery kept below full wears out slower. Kept after a restart."
        }
        Label {
            objectName: "battery-health"
            visible: w.battery.battery && w.battery.health >= 0
            width: w.tw * w.k
            text: w.healthText(w.battery)
        }
        Item { width: 1; height: 3 * w.k }
        Stepper {
            objectName: "lock-stepper"
            chosen: w.powerSel === "lock"
            label: "lock"
            text: w.idle.lock ? "after " + w.idleText(w.idle.lock) : "never"
            usable: !w.idle.own && !w.busy.length
            onStep: d => w.idleBy("lock", d)
        }
        Stepper {
            objectName: "off-stepper"
            chosen: w.powerSel === "off"
            label: "screen off"
            text: w.idle.off ? "after " + w.idleText(w.idle.off) : "never"
            usable: !w.idle.own && !w.busy.length
            onStep: d => w.idleBy("off", d)
        }
        Stepper {
            objectName: "sleep-stepper"
            visible: w.battery.battery
            chosen: w.powerSel === "sleep"
            label: "sleep"
            text: w.idle.sleep ? "on battery, " + w.idleText(w.idle.sleep) : "never on battery"
            usable: !w.idle.own && !w.busy.length
            onStep: d => w.idleBy("sleep", d)
        }
        Stepper {
            objectName: "plugged-stepper"
            chosen: w.powerSel === "plugged"
            label: "sleep"
            text: w.idle.plugged ? (w.battery.battery ? "plugged in, " : "after ") + w.idleText(w.idle.plugged)
                : (w.battery.battery ? "never plugged in" : "never")
            usable: !w.idle.own && !w.busy.length
            onStep: d => w.idleBy("plugged", d)
        }
        Label {
            objectName: "idle-note"
            width: w.tw * w.k
            color: w.text3
            font.pixelSize: Math.round(12 * w.fontScale)
            text: w.idle.own ? "Your own hypridle.conf decides these, so they're greyed out here."
                : "Counted from the last key or touch. A playing video keeps it awake in most apps."
        }
        Item { width: 1; height: 4 * w.k }
        Row {
            spacing: 8 * w.k
            Toggle {
                objectName: "resume-toggle"
                on: w.look.resume !== false
                onToggled: w.lookSet("resume", !on)
            }
            Label { text: "offer to open the last session's apps again" }
        }
    }

    // -- Time page -----------------------------------------------------------
    Column {
        objectName: "time-page"
        parent: pageScroll.contentItem
        width: w.tw * w.k
        spacing: 3 * w.k
        visible: w.page === "time"
        Row2 {
            objectName: "zone-now"
            name: w.zoneCity(w.clock.zone)
            hint: w.zoneRegion(w.clock.zone) || "time zone"
            strong: true
        }
        Field {
            id: zoneField
            objectName: "zone-field"
            width: 150 * w.k
            label: "move to another time zone..."
            onEdited: t => w.zoneFilter = t
            onAccepted: if (w.zoneMatches.length && !w.busy.length) w.zonePick(w.zoneMatches[0])
        }
        Repeater {
            model: w.zoneMatches
            Row2 {
                required property var modelData
                name: w.zoneCity(modelData)
                hint: w.zoneRegion(modelData)
                onPicked: if (!w.busy.length) w.zonePick(modelData)
            }
        }
        Label {
            width: w.tw * w.k
            visible: w.zoneFilter.trim().length > 0 && !w.zoneMatches.length
            text: "No time zone called that. Try a big city near you."
        }
        Item { visible: !w.zoneFilter.trim().length; width: 1; height: 2 * w.k }
        Row {
            visible: !w.zoneFilter.trim().length
            spacing: 8 * w.k
            Toggle {
                objectName: "clock12-toggle"
                on: !!w.look.clock12
                onToggled: w.lookSet("clock", on ? 24 : 12)
            }
            Label { text: "12-hour clock, 9:30 PM" }
        }
        Row {
            visible: !w.zoneFilter.trim().length
            spacing: 8 * w.k
            Toggle {
                objectName: "nights-toggle"
                on: !!w.look.nights
                onToggled: w.lookSet("nights", !on)
            }
            Label { text: "quiet " + (w.look.clock12 ? "11 PM to 7 AM" : "23:00 to 07:00") + ": only urgent notices" }
        }
        Row {
            visible: !w.zoneFilter.trim().length
            spacing: 8 * w.k
            Toggle {
                objectName: "windows-toggle"
                on: !!w.clock.windows
                onToggled: if (!w.busy.length) w.windowsClockSet(!on)
            }
            Label { text: "Windows on this computer too" }
        }
        Label {
            visible: !w.zoneFilter.trim().length
            width: w.tw * w.k
            color: w.text3
            font.pixelSize: Math.round(12 * w.fontScale)
            text: "On keeps the clock right in both when you switch between them."
        }
    }

    // -- Apps page -----------------------------------------------------------
    Column {
        objectName: "apps-page"
        parent: pageScroll.contentItem
        width: w.tw * w.k
        spacing: 3 * w.k
        visible: w.page === "apps" && w.appsView === "open"
        Repeater {
            model: w.defaults
            Stepper {
                required property var modelData
                required property int index
                objectName: "app-" + modelData.kind
                chosen: index === w.appRow
                label: w.appKinds[modelData.kind] || modelData.kind
                text: w.appNow(modelData)
                usable: !w.busy.length && (modelData.apps || []).length > ((modelData.apps || []).some(x => x.id === modelData.current) ? 1 : 0)
                onStep: d => w.appStep(modelData, d)
            }
        }
        Label {
            width: w.tw * w.k
            visible: !w.defaults.length
            text: "Looking at what's installed..."
        }
        Label {
            width: w.tw * w.k
            visible: w.defaults.length > 0
            color: w.text3
            font.pixelSize: Math.round(12 * w.fontScale)
            text: "What opens a link, a folder or a file of each kind. Open with, in the file manager, still picks another for one file."
        }
    }

    // -- Apps that start when you sign in ---------------------------------------
    Item {
        id: startPage
        objectName: "startup-page"
        parent: pageScroll.contentItem
        width: w.tw * w.k; height: (w.artH - w.cy - 20) * w.k
        visible: w.page === "apps" && w.appsView === "start"
        Label {
            id: startNote
            width: parent.width
            color: w.text3
            font.pixelSize: Math.round(12 * w.fontScale)
            text: !w.startupsRead ? "Looking at what starts..."
                : w.startups.length ? "These start by themselves when you sign in. A change counts from the next sign-in."
                : "Nothing starts by itself when you sign in. Add an app below."
        }
        ListView {
            id: startList
            y: startNote.height + 4 * w.k
            width: parent.width
            height: Math.max(0, Math.min(contentHeight, parent.height - y - addBox.height - 6 * w.k))
            clip: true
            spacing: w.k
            boundsBehavior: Flickable.StopAtBounds
            model: startPage.visible ? w.startups : []
            currentIndex: w.startRow
            delegate: Item {
                id: sr
                required property var modelData
                required property int index
                objectName: "start-" + modelData.id
                width: startList.width; height: 12 * w.k
                Rectangle {
                    anchors.fill: parent
                    color: sr.index === w.startRow ? w.well : "transparent"
                }
                Toggle {
                    objectName: "start-toggle-" + sr.modelData.id
                    x: 3 * w.k; y: w.k
                    on: sr.modelData.on
                    onToggled: { w.startRow = sr.index; if (!w.busy.length) w.startupSet(sr.modelData.id, !sr.modelData.on) }
                }
                Text {
                    x: 40 * w.k; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 40 * w.k - hintText.width - 8 * w.k; elide: Text.ElideRight
                    text: sr.modelData.name
                    color: sr.modelData.on ? w.text1 : w.text3
                    font.family: w.fontFamily; font.pixelSize: Math.round(13 * w.fontScale)
                    renderType: Text.NativeRendering
                }
                Text {
                    id: hintText
                    anchors.right: parent.right; anchors.rightMargin: 4 * w.k
                    anchors.verticalCenter: parent.verticalCenter
                    visible: sr.modelData.who !== "mine"
                    text: visible ? w.startHint(sr.modelData) : ""
                    color: w.text3
                    font.family: w.fontFamily; font.pixelSize: Math.round(11 * w.fontScale)
                    renderType: Text.NativeRendering
                }
                LinkText {
                    anchors.right: parent.right; anchors.rightMargin: 4 * w.k
                    anchors.verticalCenter: parent.verticalCenter
                    visible: sr.modelData.who === "mine"
                    usable: !w.busy.length
                    text: "remove"
                    onClicked: w.startupRemove(sr.modelData.id)
                }
            }
        }
        Column {
            id: addBox
            y: startList.y + startList.height + 6 * w.k
            width: parent.width
            spacing: w.k
            Field {
                id: startField
                objectName: "start-field"
                width: parent.width
                label: "add an app: type its name"
                onEdited: t => w.startFilter = t
                onAccepted: if (w.startMatches.length) w.addStart(w.startMatches[0].id)
            }
            Repeater {
                model: w.startMatches
                Item {
                    required property var modelData
                    width: addBox.width; height: 11 * w.k
                    Text {
                        x: 4 * w.k; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 40 * w.k; elide: Text.ElideRight
                        text: modelData.name
                        color: w.text2
                        font.family: w.fontFamily; font.pixelSize: Math.round(12 * w.fontScale)
                        renderType: Text.NativeRendering
                    }
                    LinkText {
                        anchors.right: parent.right; anchors.rightMargin: 4 * w.k
                        anchors.verticalCenter: parent.verticalCenter
                        usable: !w.busy.length
                        text: "start it too"
                        onClicked: w.addStart(modelData.id)
                    }
                }
            }
        }
    }

    // -- Look page -----------------------------------------------------------
    Column {
        objectName: "look-page"
        parent: pageScroll.contentItem
        width: w.tw * w.k
        spacing: (w.look.size >= 130 ? 3 : 5) * w.k
        visible: w.page === "look"
        Stepper {
            objectName: "font-stepper"
            label: "font"
            text: w.fontChoices[w.fontIndex][1]
            onStep: d => w.fontBy(d)
        }
        Stepper {
            label: "text size"
            text: w.look.size + "%"
            onStep: d => w.sizeBy(d)
        }
        Stepper {
            objectName: "season-stepper"
            label: "season"
            text: w.seasonIndex === 0 ? "by the month" : w.seasonChoices[w.seasonIndex]
            onStep: d => w.seasonBy(d)
        }
        Row {
            spacing: 8 * w.k
            Toggle {
                objectName: "titles-toggle"
                on: w.look.titles === "blackletter"
                onToggled: w.lookSet("titles", on ? "plain" : "blackletter")
            }
            Label { text: "old script for titles" }
        }
        Row {
            spacing: 8 * w.k
            Toggle {
                objectName: "apps-toggle"
                on: w.look.apps !== false
                onToggled: w.lookSet("apps", !on)
            }
            Label { text: "apps in the same colours" }
        }
        Row {
            spacing: 8 * w.k
            Toggle {
                objectName: "weather-toggle"
                on: w.look.weather !== false
                onToggled: w.lookSet("weather", !on)
            }
            Label { text: "the real weather in the graveyard" }
        }
        Label {
            width: w.tw * w.k
            color: w.text3; font.pixelSize: Math.round(12 * w.fontScale)
            text: w.look.font === "pixel" ? "Pixel is Jersey 10, drawn on the same grid as the art."
                : w.look.font === "blackletter" ? "Blackletter is Jacquarda Bastarda 9. Lovely, slower to read."
                : w.look.font === "clear" ? "Clear is Atkinson Hyperlegible, made so letters can't be mistaken for each other."
                : w.look.font === "reading" ? "Easy reading is Lexend, spaced to be easier on tired or dyslexic eyes."
                : "Terminal is your system's monospace font."
        }
        Label {
            width: w.tw * w.k
            color: w.text3; font.pixelSize: Math.round(12 * w.fontScale)
            text: "Left and Right change the font. The weather comes once you name your town on the dashboard."
        }
        LinkText {
            objectName: "look-reset"
            text: "back to how it came"
            onClicked: w.lookReset()
        }
    }

    // -- Access page ---------------------------------------------------------
    Column {
        objectName: "access-page"
        parent: pageScroll.contentItem
        width: w.tw * w.k
        spacing: 5 * w.k
        visible: w.page === "access"
        Stepper {
            label: "text size"
            text: w.look.size + "%"
            onStep: d => w.sizeBy(d)
        }
        Stepper {
            objectName: "cursor-stepper"
            label: "pointer"
            text: w.look.cursor + " px"
            onStep: d => w.cursorBy(d)
        }
        Row {
            spacing: 8 * w.k
            Toggle {
                objectName: "motion-toggle"
                on: w.look.reduceMotion
                onToggled: w.lookSet("motion", on ? "full" : "reduced")
            }
            Label { text: "less movement: no sway, no slashes, things just appear" }
        }
        Row {
            spacing: 8 * w.k
            Toggle {
                objectName: "sounds-toggle"
                on: w.look.sounds
                onToggled: w.soundsSet(!on)
            }
            Label { text: "sound effects" }
        }
        // Games: adaptive sync while a game or video fills the screen, and
        // tearing for the lowest latency if you ask.
        Row {
            spacing: 8 * w.k
            Toggle {
                objectName: "sync-toggle"
                on: w.look.sync !== false
                onToggled: w.lookSet("sync", !on)
            }
            Label { text: "smooth games: adaptive sync when a game fills the screen" }
        }
        Row {
            spacing: 8 * w.k
            Toggle {
                objectName: "tearing-toggle"
                on: !!w.look.tearing
                onToggled: w.lookSet("tearing", !on)
            }
            Label { text: "lowest latency in games: lets the game's picture tear" }
        }
        Label {
            width: w.tw * w.k
            color: w.text3; font.pixelSize: Math.round(12 * w.fontScale)
            text: "Everything works from the keys: Tab changes page, arrows move, Enter picks, Esc closes. Super+= magnifies around the pointer, Super+- less, Super+0 back. Super+/ lists every shortcut."
        }
    }

    // -- Printers page -------------------------------------------------------
    // What CUPS can see: a printer on the same network or one plugged in by
    // USB turns up by itself, with no driver to find. Which one apps print to
    // first, a test page, clearing a stuck queue, and the printer's own page
    // (ink, paper, its settings).
    Item {
        objectName: "printers-page"
        parent: pageScroll.contentItem
        width: w.tw * w.k; height: (w.artH - w.cy - 20) * w.k
        visible: w.page === "printers"
        Label {
            id: printersAbout
            objectName: "printers-about"
            width: parent.width
            text: w.printing === "none" ? "Printing isn't installed. With CUPS, Avahi and ipp-usb, printers on your network or plugged in show up here by themselves."
                : w.printing === "off" ? "The printing service isn't answering. It starts by itself when it's needed, so try again in a moment."
                : w.printing === "" ? "Looking for printers..."
                : w.printers.length ? "Printers on your network and plugged in. Apps print to yours first."
                : "No printers yet. One on the same network shows up here by itself, and so does one plugged in by USB and switched on."
        }
        ListView {
            id: printerList
            y: printersAbout.height + 5 * w.k
            width: parent.width; height: parent.height - y - (printerLinks.visible ? printerLinks.height + 4 * w.k : 0)
            clip: true
            spacing: w.k
            boundsBehavior: Flickable.StopAtBounds
            model: w.page === "printers" ? w.printers : []
            delegate: Row2 {
                required property var modelData
                objectName: "printer-row-" + modelData.name
                name: modelData.name.replace(/_/g, " ")
                hint: w.printerHint(modelData)
                strong: modelData.def
                current: modelData.name === w.printerSel
                extraRows: 15 + Math.ceil(printerLinks.height / w.k)
                onPicked: w.printerSel = modelData.name
                Column {
                    spacing: 2 * w.k
                    Label {
                        width: parent.parent.width
                        text: (modelData.info || "A printer") + (modelData.via === "usb" ? ", plugged in by USB" : modelData.via === "network" ? ", on the network" : "")
                            + (modelData.state === "paused" ? ". It's paused: switch it off and on, then clear what's waiting." : "")
                        elide: Text.ElideRight; wrapMode: Text.NoWrap
                        color: w.text3
                    }
                    Flow {
                        id: printerLinks
                        width: parent.parent.width
                        spacing: 10 * w.k
                        LinkText {
                            objectName: "printer-default-" + modelData.name
                            visible: !modelData.def
                            text: "make it yours"
                            onClicked: w.printerDefault(modelData.name)
                        }
                        LinkText {
                            objectName: "printer-test-" + modelData.name
                            text: "test page"
                            onClicked: w.printerTest(modelData.name)
                        }
                        LinkText {
                            objectName: "printer-clear-" + modelData.name
                            visible: modelData.jobs > 0
                            text: "clear " + modelData.jobs + " waiting"
                            onClicked: w.printerClear(modelData.name)
                        }
                        LinkText {
                            objectName: "printer-page-" + modelData.name
                            visible: modelData.page.length > 0
                            text: "ink and paper"
                            onClicked: w.printerPage(modelData.page)
                        }
                    }
                }
            }
            WheelHandler { onWheel: e => printerList.flick(0, e.angleDelta.y * 6) }
        }
        // One it can't find by itself (another part of an office network, or
        // an old one by its address): CUPS's own page adds it, after your password.
        Flow {
            id: printerLinks
            anchors.bottom: parent.bottom
            width: parent.width
            visible: w.printing === "on"
            LinkText {
                objectName: "printer-add"
                text: "add one by its address"
                onClicked: w.printerPage("http://localhost:631/admin")
            }
        }
    }

    // -- Add-ons page --------------------------------------------------------
    // Your own bar widgets and panels. They live in ~/.config/reaper-os/addons;
    // reaper-addon makes a new one from the moon example.
    Item {
        objectName: "addons-page"
        parent: pageScroll.contentItem
        width: w.tw * w.k; height: (w.artH - w.cy - 20) * w.k
        visible: w.page === "addons"
        Label {
            id: addonsAbout
            width: parent.width
            text: w.addons.length
                ? "Your own bar widgets and panels. They run with your rights, so add only ones you wrote or trust."
                : "No add-ons yet. Start one from the moon example: it puts the moon's phase in the bar, and a click shows when it's next full. Then change it however you like."
        }
        ListView {
            id: addonList
            y: addonsAbout.height + 5 * w.k
            width: parent.width; height: parent.height - y - addonLinks.height - 4 * w.k
            clip: true
            spacing: w.k
            boundsBehavior: Flickable.StopAtBounds
            model: w.page === "addons" ? w.addons : []
            delegate: Row2 {
                required property var modelData
                objectName: "addon-row-" + modelData.name
                name: modelData.name
                hint: w.addonHint(modelData)
                strong: modelData.on
                current: modelData.name === w.addonSel
                extraRows: modelData.about ? 26 : 13
                onPicked: w.addonSel = modelData.name
                Column {
                    spacing: 2 * w.k
                    Label {
                        width: parent.parent.width
                        visible: modelData.about.length > 0
                        text: modelData.about
                        elide: Text.ElideRight; wrapMode: Text.NoWrap
                        color: w.text3
                    }
                    Row {
                        spacing: 10 * w.k
                        Toggle {
                            objectName: "addon-toggle-" + modelData.name
                            on: modelData.on
                            onToggled: w.addonSet(modelData.name, !on)
                        }
                        LinkText {
                            y: w.k
                            visible: modelData.on && modelData.panel
                            text: "show its panel"
                            onClicked: w.addonOpen(modelData.name)
                        }
                    }
                }
            }
            WheelHandler { onWheel: e => addonList.flick(0, e.angleDelta.y * 6) }
        }
        Flow {
            id: addonLinks
            anchors.bottom: parent.bottom
            width: parent.width
            spacing: 12 * w.k
            LinkText { text: "start one from the example"; onClicked: w.addonNew() }
            LinkText { text: "open the folder"; onClicked: w.addonFolder() }
            LinkText { text: "load them again"; onClicked: w.addonReload() }
        }
    }

    // -- About page ----------------------------------------------------------
    // What this is: Reaper OS and its release name, or the rice on another
    // system; then the parts underneath, and whether a newer one is out.
    readonly property string cutin: "file://" + share + "/lock/cutin/"
    readonly property string cutChars: " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!?.,:'-+"
    readonly property bool isOs: about.kind === "os"
    // Your own password, from About: the current one, then the new one twice.
    property bool pwOpen: false
    property string pwWhy: ""
    function passwordTry() {
        if (!pwNew.text.length) { pwWhy = "Type the new password."; pwNew.input.forceActiveFocus(); return }
        if (pwNew.text !== pwAgain.text) { pwAgain.text = ""; pwWhy = "The two new ones don't match."; pwAgain.input.forceActiveFocus(); return }
        pwWhy = ""
        passwordChange(pwOld.text, pwNew.text)
    }
    // Called when it's done, or the page is left: nothing typed stays behind.
    function passwordDone() {
        const typing = pwOld.input.activeFocus || pwNew.input.activeFocus || pwAgain.input.activeFocus
        pwOpen = false
        pwOld.text = ""; pwNew.text = ""; pwAgain.text = ""
        pwWhy = ""
        if (typing) keySink.forceActiveFocus()
    }
    Item {
        objectName: "about-page"
        parent: pageScroll.contentItem
        // As tall as what's on it, so the biggest text scrolls.
        width: w.tw * w.k; height: Math.max((w.artH - w.cy - 20) * w.k, aboutCol.y + aboutCol.height)
        visible: w.page === "about"
        PixelText {
            objectName: "about-name"
            sheet: w.cutin + "big.png"; chars: w.cutChars; cellW: 13; cellH: 17; k: w.k; row: 0
            text: w.isOs ? "REAPER OS" : "THE RICE"
        }
        PixelText {
            objectName: "about-version"
            y: 21 * w.k
            visible: text.length > 0
            sheet: w.cutin + "mid.png"; chars: w.cutChars; cellW: 6; cellH: 8; k: w.k; row: 3
            text: w.isOs ? (w.about.version || "") : ("ON " + (w.about.name || "LINUX"))
        }
        Column {
            id: aboutCol
            y: 36 * w.k
            spacing: 2 * w.k
            Repeater {
                // Room for the password fields: the parts underneath step aside.
                model: w.pwOpen ? [] : [["kernel", w.about.kernel], ["desktop", w.about.desktop],
                        ["the rice", w.about.shell], ["awake", w.about.up]].filter(r => r[1])
                delegate: Row {
                    required property var modelData
                    spacing: 6 * w.k
                    Label { width: Math.round(40 * w.k * Math.max(1, w.fontScale)); text: modelData[0]; wrapMode: Text.NoWrap }
                    Text {
                        width: w.tw * w.k - Math.round(46 * w.k * Math.max(1, w.fontScale)); elide: Text.ElideRight
                        text: modelData[1]
                        color: w.text1
                        font.family: w.fontFamily; font.pixelSize: Math.round(13 * w.fontScale)
                        renderType: Text.NativeRendering
                    }
                }
            }
            Row {
                spacing: 6 * w.k
                visible: !w.pwOpen
                Label { width: Math.round(40 * w.k * Math.max(1, w.fontScale)); text: "password"; wrapMode: Text.NoWrap }
                LinkText {
                    objectName: "about-pw-open"
                    anchors.verticalCenter: parent.verticalCenter
                    text: "change your password"
                    onClicked: w.pwOpen = true
                }
            }
            Item { width: 1; height: 4 * w.k }
            Rectangle { width: (w.tw - 4) * w.k; height: w.k; color: w.seam }
            Item { width: 1; height: 2 * w.k }
            Label {
                objectName: "about-updates"
                width: (w.tw - 4) * w.k
                color: w.updState === "some" ? w.text1 : w.updState === "failed" ? w.ember : w.text2
                text: w.updState === "looking" ? "Looking for a newer " + (w.isOs ? "Reaper OS" : "rice") + "..."
                    : w.updState === "none" ? "You have the newest " + (w.isOs ? "Reaper OS." : "rice.")
                    : w.updState === "some" ? (w.updList.length === 1 ? "An update is out: " : w.updList.length + " updates are out: ")
                        + w.updList.map(l => l.split(" ")[0].replace(/^reaper-os-/, "") + " " + (l.split(" ")[2] || "")).join(", ") + "."
                    : w.updState === "others" ? "You have the newest " + (w.isOs ? "Reaper OS" : "rice") + ". "
                        + [w.updOthers.arch === 1 ? "Arch has 1 update" : w.updOthers.arch > 1 ? "Arch has " + w.updOthers.arch + " updates" : "",
                           w.updOthers.firmware === 1 ? "a firmware update is out" : w.updOthers.firmware > 1 ? w.updOthers.firmware + " firmware updates are out" : ""]
                          .filter(t => t.length).join(", and ") + "."
                    : w.updState === "failed" ? "Couldn't look for updates. Is the network up?"
                    : w.isOs ? "Each update takes a snapshot first, so you can go back." : "Updates bring the rice up to date."
            }
            Row {
                spacing: 10 * w.k
                LinkText {
                    objectName: "about-check"
                    visible: w.updState !== "some" && w.updState !== "others"
                    usable: w.updState !== "looking"
                    text: w.updState === "none" || w.updState === "failed" ? "look again" : "look for updates"
                    onClicked: w.updateCheck()
                }
                LinkText {
                    objectName: "about-update"
                    visible: w.updState === "some" || w.updState === "others"
                    text: "update now"
                    onClicked: w.updateRun()
                }
            }
            Item { width: 1; height: 4 * w.k; visible: w.pwOpen }
            Rectangle { width: (w.tw - 4) * w.k; height: w.k; color: w.seam; visible: w.pwOpen }
            Item { width: 1; height: 2 * w.k; visible: w.pwOpen }
            Label {
                objectName: "about-password"
                visible: w.pwOpen
                width: (w.tw - 4) * w.k
                color: w.pwWhy.length ? w.ember : w.text2
                text: w.pwWhy.length ? w.pwWhy
                    : "Your current password, then the new one twice. Sign in, the lock screen and the admin prompt take the new one at once."
            }
            Column {
                visible: w.pwOpen
                spacing: 3 * w.k
                Field {
                    id: pwOld
                    objectName: "about-pw-current"
                    width: 140 * w.k
                    secret: true
                    label: "current password"
                    takeFocus: w.pwOpen
                    next: pwNew
                    onAccepted: pwNew.input.forceActiveFocus()
                }
                Field {
                    id: pwNew
                    objectName: "about-pw-new"
                    width: 140 * w.k
                    secret: true
                    label: "new password"
                    next: pwAgain
                    onEdited: w.pwWhy = ""
                    onAccepted: pwAgain.input.forceActiveFocus()
                }
                Field {
                    id: pwAgain
                    objectName: "about-pw-again"
                    width: 140 * w.k
                    secret: true
                    label: "the new one again"
                    next: pwOld
                    onEdited: w.pwWhy = ""
                    onAccepted: w.passwordTry()
                }
            }
            Row {
                spacing: 10 * w.k
                visible: w.pwOpen
                LinkText {
                    objectName: "about-pw-change"
                    visible: w.pwOpen
                    usable: !w.busy.length
                    text: "change it"
                    onClicked: w.passwordTry()
                }
                LinkText {
                    objectName: "about-pw-keep"
                    visible: w.pwOpen
                    text: "keep the old one"
                    onClicked: w.passwordDone()
                }
            }
            // The reaper's bond with you, and a way to start it over.
            Item { width: 1; height: 4 * w.k; visible: w.bond.length > 0 && !w.pwOpen }
            Rectangle { width: (w.tw - 4) * w.k; height: w.k; color: w.seam; visible: w.bond.length > 0 && !w.pwOpen }
            Item { width: 1; height: 2 * w.k; visible: w.bond.length > 0 && !w.pwOpen }
            Label {
                objectName: "about-bond"
                visible: w.bond.length > 0 && !w.pwOpen
                width: (w.tw - 4) * w.k
                color: w.forgetAsk ? w.text1 : w.text2
                text: w.forgetAsk ? "He'll forget every day you've had together, and the candles and flowers on the hill. Sure?"
                                  : w.bond
            }
            Row {
                spacing: 10 * w.k
                visible: w.bond.length > 0 && !w.pwOpen
                LinkText {
                    objectName: "about-forget"
                    text: w.forgetAsk ? "yes, start over" : "make him forget you"
                    onClicked: { if (w.forgetAsk) { w.forgetAsk = false; w.forgetMe() } else w.forgetAsk = true }
                }
                LinkText {
                    objectName: "about-keep"
                    visible: w.forgetAsk
                    text: "keep it"
                    onClicked: w.forgetAsk = false
                }
            }
        }
    }

    // How it's going, along the bottom.
    Text {
        x: w.tx * w.k; y: (w.artH - 15) * w.k
        width: (w.tw - 24) * w.k; elide: Text.ElideRight
        text: w.busy.length ? w.busy : w.message
        color: w.busy.length ? w.text1 : (w.messageBad ? w.ember : w.ochre)
        font.family: w.fontFamily; font.pixelSize: Math.round(12 * w.fontScale); font.bold: w.fontBold && (w.busy.length > 0)
        renderType: Text.NativeRendering
        opacity: w.busy.length ? (blink.on ? 1 : 0.55) : 1
        Timer { id: blink; property bool on: true; interval: 500; repeat: true; running: w.busy.length > 0 && w.animate; onTriggered: on = !on }
    }
    Text {
        anchors.right: parent.right; anchors.rightMargin: 6 * w.k
        y: 6 * w.k
        text: "esc"
        color: xh.hovered ? w.text1 : w.text3
        font.family: w.fontFamily; font.pixelSize: Math.round(11 * w.fontScale)
        renderType: Text.NativeRendering
        HoverHandler { id: xh; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: w.closeRequested() }
    }
}
