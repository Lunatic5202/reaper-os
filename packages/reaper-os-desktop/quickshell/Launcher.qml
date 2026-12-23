// The app launcher: Super+Space (Hyprland's global shortcut reaper:launcher)
// or a tap on the reaper in the bar opens it on the focused screen. Type,
// Enter opens the app, Esc or a click outside closes it. ">" lists actions
// (day, night, lock, power); a sum shows its answer and Enter copies it.
// It dithers in over 180 ms and out over 120 ms (none with
// REAPER_REDUCED_MOTION=1); the window stays until it has gone.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io

Scope {
    id: root
    property bool open: false
    // What's in the Trash and which drives are plugged in, looked at again
    // each time the launcher opens.
    onOpenChanged: if (open) { Trash.look(); Drives.look(); Vpn.look(); Hotspot.look(); Airplane.look(); Touchpad.look(); ScreenTurn.look() }
    // Apps start from Hyprland, not from the shell, so they get the session's
    // settings (like Qt following the graveyard palette) and live on if the
    // shell restarts. Field codes (%U and the like) mean nothing here.
    function launch(e) {
        const raw = e.execString ? e.execString.replace(/%[fFuUdDnNickvm]/g, "").trim() : ""
        if (!raw) { e.execute(); return }
        const q = s => "'" + String(s).replace(/'/g, "'\\''") + "'"
        const cmd = (e.workingDirectory ? "cd " + q(e.workingDirectory) + " && " : "")
            + (e.runInTerminal ? "reaper-terminal " : "") + raw
        // Hyprland's Lua config takes a dispatch as Lua: the command goes in
        // as a Lua string, every quote and backslash escaped.
        const lua = s => '"' + String(s).replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n") + '"'
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.exec_cmd(" + lua(cmd) + ")"])
    }

    function toggle() { open = !open }

    property real reveal: open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Motion.ms(root.open ? 180 : 120); easing.type: root.open ? Easing.OutCubic : Easing.InCubic } }

    GlobalShortcut {
        appid: "reaper"
        name: "launcher"
        description: "Open the Reaper OS app launcher"
        onPressed: root.toggle()
    }

    // Installed apps that want to be shown, as plain data for the panel. The
    // terminal's client and server entries are plumbing, not apps to pick.
    readonly property var entries: DesktopEntries.applications.values
        .filter(e => e && !e.noDisplay && !/foot-?(client|server)$/i.test(e.id || ""))
    readonly property var apps: entries.map(e => ({
        name: e.name,
        id: e.id || "",
        generic: e.genericName || "",
        keywords: e.keywords || [],
        icon: e.icon ? Quickshell.iconPath(e.icon, true) : ""
    }))

    // "/" in the launcher: reaper-find looks through your home folder a moment
    // after you stop typing. One search at a time (each gives up after 2 s);
    // words typed meanwhile are looked for when it ends, and an old answer is
    // never shown for new words.
    Scope {
        id: finder
        property var found: []
        property string words: ""
        property string asked: ""
        function look(w) {
            words = w
            if (w.length === 0) { found = []; return }
            settle.restart()
        }
        Timer {
            id: settle
            interval: 150
            onTriggered: {
                if (search.running || finder.words.length === 0) return
                finder.asked = finder.words
                search.command = ["reaper-find", finder.words]
                search.running = true
            }
        }
        Process {
            id: search
            stdout: StdioCollector {
                onStreamFinished: if (finder.asked === finder.words) finder.found = text.split("\n").filter(l => l.length > 0)
            }
            onRunningChanged: if (!running && finder.asked !== finder.words) settle.restart()
        }
    }

    // "+" in the launcher: reaper-get looks in Arch's packages a moment after
    // you stop typing, one search at a time, like the files above.
    Scope {
        id: getter
        property var found: []
        property string words: ""
        property string asked: ""
        readonly property bool busy: words.length >= 2 && (pause.running || seek.running || asked !== words)
        function look(w) {
            words = w
            if (w.length < 2) { found = []; asked = w; return }
            pause.restart()
        }
        Timer {
            id: pause
            interval: 250
            onTriggered: {
                if (seek.running || getter.words.length < 2) return
                getter.asked = getter.words
                seek.command = ["reaper-get", "search", getter.words]
                seek.running = true
            }
        }
        Process {
            id: seek
            stdout: StdioCollector {
                onStreamFinished: if (getter.asked === getter.words) getter.found = text.split("\n").filter(l => l.length > 0)
            }
            onRunningChanged: if (!running && getter.asked !== getter.words) pause.restart()
        }
    }

    property bool live: false
    readonly property var liveActions: live ? [
        { id: "install", name: "Install Reaper OS", hint: "onto this computer, or just the rice", keywords: ["installer", "setup", "disk"] }
    ] : []
    // One for each USB drive or card that's mounted.
    readonly property var driveActions: Drives.list.map(o => ({ id: "eject " + o.drive, name: "Safely remove " + o.name, hint: "unmount it, then unplug it", keywords: ["eject", "usb", "drive", "stick", "card", "unmount", "unplug", "remove"] }))
    // One for each VPN you've added in Settings > Wi-Fi.
    readonly property var vpnActions: Vpn.list.map(v => ({ id: "vpn " + v.name, name: (v.active ? "Switch off " : "Switch on ") + v.name,
        hint: v.active ? "your VPN, on now" : "your VPN", keywords: ["vpn", "wireguard", "openvpn", "private", "tunnel"] }))
    // One for each app whose notifications you've hushed.
    readonly property var hushActions: Hush.apps.map(a => ({ id: "unhush " + a, name: "Let " + a + " notify you again",
        hint: "its notifications are hushed", keywords: ["hush", "hushed", "notifications", "mute", "unmute", "pop-ups", a.toLowerCase()] }))
    // Share this computer's internet over Wi-Fi, when it has an adapter.
    readonly property var hotspotActions: !Hotspot.can ? [] : Hotspot.on
        ? [{ id: "hotspot", name: "Stop sharing your internet", hint: "the hotspot " + Hotspot.name + ", on now", keywords: ["hotspot", "tether", "share", "wifi", "phone", "access point"] }]
        : [{ id: "hotspot", name: "Share your internet over Wi-Fi", hint: "a hotspot for your phone or a friend's laptop; Wi-Fi you're on may drop", keywords: ["hotspot", "tether", "share", "wifi", "phone", "access point", "internet"] }]
    // Airplane mode: every radio off, the same as the laptop's key.
    readonly property var airplaneActions: !Airplane.can ? [] : Airplane.on
        ? [{ id: "airplane", name: "Airplane mode off", hint: "Wi-Fi back on, and Bluetooth if it was on", keywords: ["airplane", "flight", "plane", "radio", "wifi", "bluetooth", "offline"] }]
        : [{ id: "airplane", name: "Airplane mode on", hint: "Wi-Fi and Bluetooth off, for a flight", keywords: ["airplane", "flight", "plane", "radio", "wifi", "bluetooth", "offline"] }]
    readonly property var touchpadActions: !Touchpad.can ? [] : Touchpad.on
        ? [{ id: "touchpad", name: "Touchpad off", hint: "while a mouse does the work; it comes back when you sign in", keywords: ["touchpad", "trackpad", "mouse", "pointer", "disable"] }]
        : [{ id: "touchpad", name: "Touchpad on", hint: "it's off now", keywords: ["touchpad", "trackpad", "mouse", "pointer", "enable"] }]
    readonly property var rotationActions: !ScreenTurn.can ? [] : ScreenTurn.locked
        ? [{ id: "rotation", name: "Let the screen turn", hint: "it's held as it is now", keywords: ["rotate", "rotation", "tablet", "portrait", "landscape", "unlock"] }]
        : [{ id: "rotation", name: "Lock the screen's rotation", hint: "hold it as it is, for reading in bed", keywords: ["rotate", "rotation", "tablet", "portrait", "landscape", "lock"] }]
    readonly property var actions: liveActions.concat(driveActions, vpnActions, hushActions, hotspotActions, airplaneActions, touchpadActions, rotationActions, [
        Portal.caught ? { id: "wifi-sign-in", name: "Sign in to this Wi-Fi", hint: "its page, in your browser", keywords: ["portal", "captive", "hotel", "airport", "login", "internet", "network", "wifi"] } : null,
        { id: "day", name: "Day", hint: "stay in daylight", keywords: ["light", "sun", "mode"] },
        { id: "night", name: "Night", hint: "stay in the dark", keywords: ["dark", "moon", "mode"] },
        { id: "auto", name: "Follow the clock", hint: "day and night by the hour", keywords: ["auto", "mode"] },
        { id: "companion", name: "Show or hide the reaper", hint: "the companion in the corner", keywords: ["deathreaper", "companion"] },
        { id: "lock", name: "Lock", hint: "he sleeps while you're away", keywords: ["screen"] },
        { id: "get", name: "Get an app", hint: "from Arch's packages, or type + and its name", keywords: ["install", "app", "store", "software", "package", "download", "add", "pacman"] },
        { id: "remove", name: "Remove an app", hint: "and what only it needed, or type - and its name", keywords: ["uninstall", "delete", "app", "software", "package", "pacman"] },
        { id: "update", name: "Update Reaper OS", hint: "the newest packages, with a snapshot first", keywords: ["upgrade", "new", "version", "firmware", "arch"] },
        { id: "settings", name: "Settings", hint: "Wi-Fi, Bluetooth, screens, sound, mouse, keyboard; Super+,", keywords: ["wifi", "vpn", "wireguard", "openvpn", "bluetooth", "display", "monitor", "sound", "audio", "speakers", "headphones", "microphone", "mouse", "touchpad", "trackpad", "keyboard", "layout", "network", "resolution", "battery", "charge", "power", "time", "clock", "timezone", "time zone", "sleep", "idle", "screen off", "auto lock", "default apps", "browser", "open with"] },
        { id: "wificode", name: "Share this Wi-Fi as a code", hint: "a phone's camera joins it, no typing", keywords: ["wifi", "wi-fi", "qr", "password", "share", "phone", "guest", "network", "join", "hotspot"] },
        { id: "startup", name: "Apps that start when you sign in", hint: "switch one off, or start one too", keywords: ["startup", "autostart", "login", "sign in", "boot", "background", "slow"] },
        { id: "printers", name: "Printers", hint: "which one apps use, a test page, a stuck queue, adding one", keywords: ["printer", "print", "printing", "cups", "ink", "paper", "queue", "test page"] },
        { id: "about", name: "About Reaper OS", hint: "the release, and look for updates", keywords: ["version", "release", "system", "info", "fastfetch", "kernel"] },
        { id: "clean", name: "Clean up after an old rice", hint: "what another setup left behind that breaks this one", keywords: ["rice", "leftovers", "conflict", "fix", "broken", "doctor", "waybar", "dotfiles"] },
        { id: "project", name: "Switch the second screen", hint: "side by side, the same picture, one or the other (Super+P)", keywords: ["projector", "mirror", "duplicate", "extend", "display", "monitor", "screen", "hdmi", "present"] },
        Trash.count > 0 ? { id: "trash", name: "Empty the trash", hint: Trash.hint(Trash.count, Trash.bytes), keywords: ["bin", "recycle", "delete", "deleted", "garbage", "rubbish", "space", "disk", "free"] } : null,
        { id: "room", name: "Make room on the disk", hint: "pacman's old downloads; your own files stay", keywords: ["disk", "space", "full", "storage", "cache", "free", "tidy"] },
        { id: "force-close", name: "Force close a window", hint: "an app that stopped answering: click it, Esc to cancel; Super+Shift+Q for this one", keywords: ["kill", "frozen", "stuck", "not responding", "hung", "freeze", "xkill", "quit"] },
        { id: "keys", name: "Keys", hint: "every shortcut, on Super+/", keywords: ["shortcuts", "help", "cheat", "bindings"] },
        { id: "welcome", name: "Welcome again", hint: "the first-boot tour", keywords: ["tour", "intro", "help", "start"] },
        { id: "sound", name: "Sound on or off", hint: "clicks for panels, notifications, the lock", keywords: ["audio", "clicks", "mute"] },
        { id: "ambience", name: "Graveyard ambience", hint: "wind and candles, very low", keywords: ["sound", "wind", "ambient", "music"] },
        { id: "power", name: "Power", hint: "sleep, log out, restart, shut down", keywords: ["session", "logout", "reboot", "shutdown", "off", "sleep", "suspend", "hibernate"] },
        { id: "dashboard", name: "Dashboard", hint: "calendar, music, notices; Super+D", keywords: ["calendar", "date", "music", "notifications", "cpu", "memory"] },
        { id: "overview", name: "Every window", hint: "the overview; Super+Tab", keywords: ["windows", "overview", "expose", "workspaces"] },
        { id: "osk", name: "Keys on screen", hint: "a keyboard along the bottom, for a touchscreen", keywords: ["on-screen keyboard", "osk", "virtual keyboard", "tablet", "touch", "type"] },
        { id: "busy", name: "What's busy", hint: "apps by CPU and memory, end one that's stuck; Ctrl+Shift+Esc", keywords: ["task manager", "processes", "top", "htop", "cpu", "memory", "ram", "slow", "kill", "end task", "system monitor"] },
        { id: "clipboard", name: "Clipboard history", hint: "what you copied; Super+V", keywords: ["copy", "paste", "history"] },
        { id: "emoji", name: "Emoji", hint: "type a name, Enter copies it; Super+.", keywords: ["emoticon", "smiley", "symbol"] },
        { id: "shot-region", name: "Screenshot a region", hint: "saved and copied; Print", keywords: ["screenshot", "capture", "grab", "snip"] },
        { id: "shot-screen", name: "Screenshot the screen", hint: "saved and copied; Shift+Print", keywords: ["screenshot", "capture", "grab"] },
        { id: "record", name: "Record the screen", hint: "with the computer's sound, or stop recording; Super+Shift+R", keywords: ["video", "screencast", "capture", "recording", "clip"] },
        { id: "record-voice", name: "Record the screen and your voice", hint: "the computer's sound and your mic, for a game review or a walkthrough; headphones keep out the echo", keywords: ["video", "screencast", "capture", "recording", "mic", "microphone", "narrate", "voiceover", "tutorial"] },
        { id: "markup", name: "Mark up a screenshot", hint: "the last one; Super+Shift+M", keywords: ["annotate", "draw", "arrow", "blur", "hide", "edit", "crop"] },
        { id: "text", name: "Copy text from the screen", hint: "drag over words; Super+Shift+T", keywords: ["ocr", "read", "scan", "extract", "words"] },
        { id: "code", name: "Scan a QR code on the screen", hint: "drag over it: a link opens, a Wi-Fi code joins; Super+Shift+B", keywords: ["qr", "barcode", "scan", "code", "wifi", "link", "read"] },
        { id: "colour", name: "Pick a colour", hint: "click a pixel, its hex is copied; Super+Shift+C", keywords: ["color", "picker", "eyedropper", "hex", "rgb"] },
        { id: "notes", name: "Quick notes", hint: "one page, always there; Super+N", keywords: ["note", "todo", "tasks", "jot", "scratch", "list"] },
        { id: "nightlight", name: "Night light", hint: "off, at night, or always", keywords: ["warm", "blue", "sunset", "eyes"] },
        Quiet.shown
            ? { id: "quiet-off", name: "Notifications back on", hint: Quiet.held > 0 ? Quiet.held + " held, all in the dashboard" : "ends quiet mode", keywords: ["quiet", "dnd", "disturb", "notifications"] }
            : { id: "quiet", name: "Quiet notifications", hint: "until you turn it off; or type quiet 1h", keywords: ["dnd", "disturb", "silence", "notifications", "mute"] },
        { id: "awake", name: "Keep awake", hint: "no dimming, lock or sleep", keywords: ["caffeine", "inhibit", "idle", "sleep"] },
        Hourglass.running
            ? { id: "hourglass-stop", name: "Stop the hourglass", hint: Hourglass.label + " timer", keywords: ["timer", "cancel", "stop"] }
            : { id: "hourglass", name: "Hourglass", hint: "type timer 25, timer 90s or timer 1h", keywords: ["timer", "countdown", "alarm"] },
        Hourglass.running
            ? null
            : { id: "focus", name: "Focus", hint: "25 minutes, notifications wait; or type focus 50", keywords: ["pomodoro", "concentrate", "study", "work", "deep"] },
        Phone.installed ? { id: "phone", name: "Phone", hint: "pair, send files, settings; KDE Connect", keywords: ["kdeconnect", "android", "iphone", "pair", "mobile"] } : null,
        Phone.here ? { id: "phone-ring", name: "Ring your phone", hint: "to find " + Phone.name, keywords: ["find", "lost", "kdeconnect", "mobile"] } : null
    ]).filter(a => a !== null)
    signal sessionRequested()
    signal keysRequested()
    signal welcomeRequested()
    signal installRequested()
    signal settingsRequested()
    signal aboutRequested()
    signal startupRequested()
    signal printersRequested()
    signal wifiCodeRequested()

    function run(id) {
        open = false
        if (id === "day" || id === "night" || id === "auto") Mode.set(id)
        else if (id === "lock") Quickshell.execDetached(["reaper-lock"])
        else if (id === "companion") Quickshell.execDetached(["qs", "-p", "/usr/share/deathreaper/quickshell", "ipc", "call", "deathreaper", "toggle"])
        else if (id === "update") Quickshell.execDetached(["reaper-terminal", "--hold", "--title", "Reaper OS update", "reaper-update"])
        else if (id === "project") Quickshell.execDetached(["reaper-project"])
        else if (id === "trash") Trash.empty()
        else if (id === "wifi-sign-in") Portal.open()
        else if (id.indexOf("eject ") === 0) Drives.eject(id.slice(6))
        else if (id.indexOf("vpn ") === 0) Vpn.toggle(id.slice(4))
        else if (id.indexOf("unhush ") === 0) Hush.set(id.slice(7), false)
        else if (id === "hotspot") Hotspot.toggle()
        else if (id === "airplane") Airplane.toggle()
        else if (id === "touchpad") Touchpad.toggle()
        else if (id === "rotation") ScreenTurn.toggle()
        else if (id === "osk") Osk.toggle()
        else if (id === "force-close")
            // After a moment, so the launcher is gone before the click.
            Quickshell.execDetached(["sh", "-c", "sleep 0.2; notify-send -a 'Reaper OS' -t 4000 'Force close' 'Click the window that stopped answering. Esc cancels.'; exec hyprctl kill"])
        else if (id === "room") Quickshell.execDetached(["reaper-terminal", "--title", "Make room on the disk", "reaper-disk", "--tidy"])
        else if (id === "clean") Quickshell.execDetached(["reaper-terminal", "--hold", "--title", "Clean up after an old rice", "reaper-clean", "--ask"])
        else if (id === "keys") keysRequested()
        else if (id === "welcome") welcomeRequested()
        else if (id === "install") installRequested()
        else if (id === "settings") settingsRequested()
        else if (id === "about") aboutRequested()
        else if (id === "startup") startupRequested()
        else if (id === "printers") printersRequested()
        else if (id === "wificode") wifiCodeRequested()
        else if (id === "sound") Sound.set(!Sound.ui, Sound.ambience)
        else if (id === "ambience") Sound.set(Sound.ui, !Sound.ambience)
        else if (id === "power") sessionRequested()
        else if (id === "nightlight") NightLight.cycle()
        else if (id === "awake") Awake.toggle()
        else if (id === "quiet") Quiet.set(true)
        else if (id === "quiet-off") Quiet.end()
        else if (id === "hourglass-stop") Hourglass.stop()
        else if (id === "focus") Hourglass.start(25 * 60, true)
        else if (id === "phone") Phone.open()
        else if (id === "phone-ring") Phone.ring()
        else {
            const call = { dashboard: ["dashboard", "toggle"], overview: ["overview", "toggle"], clipboard: ["clipboard", "toggle"], busy: ["busy", "toggle"],
                           emoji: ["emoji", "toggle"], "shot-region": ["capture", "region"], "shot-screen": ["capture", "screen"],
                           record: ["capture", "record"], "record-voice": ["capture", "recordVoice"], markup: ["capture", "edit", ""], text: ["capture", "text"], code: ["capture", "code"],
                           colour: ["capture", "colour"], notes: ["notes", "toggle"] }[id]
            // After a moment, so the launcher has faded before a screenshot.
            if (call) Quickshell.execDetached(["sh", "-c", 'sleep 0.2; exec qs -p /usr/share/reaper-os/quickshell ipc call "$@"', "sh"].concat(call))
        }
    }

    LazyLoader {
        active: root.open || root.reveal > 0
        PanelWindow {
            id: win
            screen: {
                const m = Hyprland.focusedMonitor
                for (const s of Quickshell.screens) if (m && s.name === m.name) return s
                return Quickshell.screens[0]
            }
            anchors { top: true; bottom: true; left: true; right: true }
            color: Qt.rgba(0x13 / 255, 0x12 / 255, 0x17 / 255, 0.5 * root.reveal)
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-launcher"
            // While it fades out, keys already go back to your windows.
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            // Clicks pass through as soon as it starts closing.
            mask: Region { item: clickArea }
            Item { id: clickArea; width: root.open ? win.width : 0; height: root.open ? win.height : 0 }

            TapHandler { onTapped: root.open = false }

            LauncherPanel {
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                id: panel
                x: Math.round((win.width - width) / 2 / panel.k) * panel.k
                y: Math.round(win.height * 0.22 / panel.k) * panel.k
                apps: root.apps
                actions: root.actions
                reveal: root.reveal
                animate: !Motion.reduced
                focus: true
                onAct: id => root.run(id)
                onCopy: text => { Quickshell.clipboardText = text; root.open = false }
                onTimer: (seconds, focus) => { Hourglass.start(seconds, focus); root.open = false }
                onShot: seconds => { root.open = false; Quickshell.execDetached(["qs", "-p", "/usr/share/reaper-os/quickshell", "ipc", "call", "capture", "later", String(seconds)]) }
                onQuiet: seconds => { if (seconds > 0) Quiet.setFor(seconds); else Quiet.set(true); root.open = false }
                files: finder.found
                onFind: words => finder.look(words)
                packages: getter.found
                looking: getter.busy
                onLookup: words => getter.look(words)
                // pacman shows what comes with it and asks before installing.
                onRemoveApp: index => {
                    const e = root.entries[index]
                    root.open = false
                    if (e && /^[A-Za-z0-9_][A-Za-z0-9_.+-]{0,149}$/.test(e.id || ""))
                        Quickshell.execDetached(["reaper-terminal", "--title", "Remove " + e.name, "reaper-get", "remove", e.id])
                }
                onGetApp: name => { root.open = false; Quickshell.execDetached(["reaper-terminal", "--title", "Get " + name.replace(/^flathub:/, ""), "reaper-get", "install", name]) }
                onOpenFile: path => { root.open = false; Quickshell.execDetached(["xdg-open", path]) }
                // Picked by hand, never on its own: the words go to DuckDuckGo in your browser.
                onSearch: words => { root.open = false; Quickshell.execDetached(["xdg-open", "https://duckduckgo.com/?q=" + encodeURIComponent(words)]) }
                Component.onCompleted: reset()
                onClosed: root.open = false
                onLaunch: index => {
                    const e = root.entries[index]
                    root.open = false
                    if (e) root.launch(e)
                }
                TapHandler {}   // taps on the panel don't close it
            }
        }
    }
}
