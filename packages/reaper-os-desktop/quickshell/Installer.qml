// The installer window, on the live USB only: Super+I, "> install" in the
// launcher, or `qs ipc call installer open`. It asks reaper-install what's in
// the computer, shows InstallerPanel, and runs reaper-install with the answers
// (the password goes over a pipe, never into a file). Esc hides it; while it
// installs it keeps going, and Super+I brings the progress back.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root
    property bool open: false
    property bool loaded: false
    property bool live: false
    property var info: null
    property var zones: ["UTC"]
    property bool running: false
    property int phase: -1
    property int picks: 0
    property int picksTotal: 0
    property string lastLine: ""
    property int result: -1
    property string pending: ""        // what goes down the pipe once reaper-install starts
    signal wifiRequested()             // the Settings window's Wi-Fi page, then back here

    Process {
        command: ["test", "-d", "/run/archiso"]
        running: true
        onExited: (code, status) => root.live = code === 0
    }

    function show() {
        if (!live) return
        loaded = true
        open = true
        if (!running && result < 0) {
            info = null
            probe.running = true
        }
        if (zones.length < 2) zoneList.running = true
    }
    function hide() { open = false }

    IpcHandler {
        target: "installer"
        function open(): void { root.show() }
        function hide(): void { root.hide() }
    }

    Process {
        id: probe
        command: ["sudo", "-n", "/usr/local/bin/reaper-install", "probe"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.info = JSON.parse(text) }
                catch (e) {
                    root.info = { gpus: [], disks: [], roots: [], online: false, repo: false,
                                  nvidia: false, amd: false, intel: false, accessibility: false }
                }
            }
        }
    }
    Process {
        id: zoneList
        command: ["timedatectl", "list-timezones"]
        stdout: StdioCollector {
            onStreamFinished: {
                const z = text.split("\n").filter(s => s.length > 0)
                if (z.length) root.zones = z
            }
        }
    }

    function feed(line) {
        const m = /^@@ (phase|picks|done) (-?\d+)(?: (\d+))?/.exec(line)
        if (m) {
            if (m[1] === "phase") phase = parseInt(m[2])
            else if (m[1] === "picks") { picks = parseInt(m[2]); picksTotal = parseInt(m[3] || "0") }
            return
        }
        const t = line.trim()
        if (t.length) lastLine = t.length > 200 ? t.slice(0, 200) : t
    }
    function begin(cmd, input) {
        phase = -1; picks = 0; picksTotal = 0; lastLine = ""; result = -1
        pending = input
        work.command = cmd
        running = true
        work.running = true
    }
    Process {
        id: work
        stdinEnabled: true
        stdout: SplitParser { onRead: line => root.feed(line) }
        stderr: SplitParser { onRead: line => root.feed(line) }
        onStarted: {
            if (root.pending.length) write(root.pending)
            root.pending = ""
            stdinEnabled = false
        }
        onExited: (code, status) => {
            root.running = false
            root.result = code === 0 ? 0 : Math.max(1, code)
            stdinEnabled = true
            if (!root.open)
                Quickshell.execDetached(["notify-send", "--app-name=Reaper",
                    code === 0 ? "Reaper OS is installed" : "The install stopped",
                    code === 0 ? "Restart whenever you're ready." : "Press Super+I to see where it stopped."])
        }
    }

    property real reveal: open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Motion.ms(root.open ? 420 : 200); easing.type: root.open ? Easing.OutCubic : Easing.InCubic } }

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
            color: Qt.rgba(0x0b / 255, 0x0a / 255, 0x0d / 255, 0.6 * root.reveal)
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-installer"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: clickArea }
            Item { id: clickArea; width: root.open ? win.width : 0; height: root.open ? win.height : 0 }

            InstallerPanel {
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                id: panel
                x: Math.round((win.width - width) / 2)
                y: Math.round((win.height - height) / 2)
                reveal: root.reveal
                animate: !Motion.reduced
                reaperMeta: SceneFiles.sprites || reaperMeta
                info: root.info
                zones: root.zones
                running: root.running
                phase: root.phase
                picks: root.picks
                picksTotal: root.picksTotal
                lastLine: root.lastLine
                result: root.result
                focus: true
                Connections {
                    target: root
                    function onOpenChanged() { if (root.open) panel.forceActiveFocus() }
                }
                Component.onCompleted: forceActiveFocus()
                onInstall: (answers, password) => root.begin(
                    ["sudo", "-n", "/usr/local/bin/reaper-install", "guided", "-"],
                    password + "\n" + JSON.stringify(answers) + "\n")
                onInstallRice: (dev, sub) => root.begin(
                    ["sudo", "-n", "/usr/local/bin/reaper-install", "rice-to", dev].concat(sub ? [sub] : []), "")
                onRecheck: { root.info = null; probe.running = true }
                onWifi: { root.hide(); root.wifiRequested() }
                onClassic: {
                    root.hide()
                    Quickshell.execDetached(["reaper-terminal", "--title", "Install Reaper OS", "reaper-install"])
                }
                onShowLog: Quickshell.execDetached(["reaper-terminal", "--title", "Install log", "less", "+G", "/var/log/reaper-install.log"])
                onRestart: Quickshell.execDetached(["systemctl", "reboot"])
                onCloseRequested: root.hide()
                onRetry: root.result = -1
            }
        }
    }
}
