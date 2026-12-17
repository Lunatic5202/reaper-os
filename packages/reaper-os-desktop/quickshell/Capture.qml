// Screenshots and screen recording.
//   Print          a region (drag over it; Esc cancels)
//   Shift+Print    the whole screen
//   Super+Shift+S  the capture panel: region, window, screen, or record
//   Super+Shift+R  record the screen, or stop the recording
//   Super+Shift+M  mark up the last screenshot (Markup.qml); a screenshot's
//                  notice has a "Mark up" button too
//   Super+Shift+C  pick a colour off the screen: its hex is copied
//   Super+Shift+T  copy the words in a region (tesseract, if installed)
//   Super+Shift+B  read a QR code or barcode in a region (zbar, if installed)
//   "screenshot 5" in the launcher: the whole screen after 5 seconds, time to open a menu
// Also `qs ipc call capture region|window|screen|record|stop|toggle|colour|text|edit [file]|later SECONDS`.
// The work is done by reaper-shot (grim, slurp and wf-recorder). Screenshots
// are saved and copied; a recording shows a blinking dot and its time on the
// bar until it's stopped.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root
    property bool open: false
    function toggle() { open = !open }

    property bool recording: rec.running
    onRecordingChanged: Reaper.busy = recording
    property real startedAt: 0
    property int recordSecs: 0
    property bool canRecord: true
    property string lastFile: ""

    property real reveal: open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Motion.ms(root.open ? 170 : 120); easing.type: root.open ? Easing.OutCubic : Easing.InCubic } }

    GlobalShortcut { appid: "reaper"; name: "capture"; description: "Open the capture panel"; onPressed: root.toggle() }
    GlobalShortcut { appid: "reaper"; name: "screenshot"; description: "Take a screenshot of a region"; onPressed: root.take("region") }
    GlobalShortcut { appid: "reaper"; name: "screenshot-screen"; description: "Take a screenshot of the screen"; onPressed: root.take("screen") }
    GlobalShortcut { appid: "reaper"; name: "text"; description: "Copy the words in a region"; onPressed: root.take("text") }
    GlobalShortcut { appid: "reaper"; name: "code"; description: "Read a QR code or barcode on the screen"; onPressed: root.take("code") }
    GlobalShortcut { appid: "reaper"; name: "colour"; description: "Pick a colour off the screen"; onPressed: root.take("colour") }
    GlobalShortcut { appid: "reaper"; name: "markup"; description: "Mark up the last screenshot"; onPressed: root.edit("") }
    GlobalShortcut { appid: "reaper"; name: "record"; description: "Record the screen, or stop recording"; onPressed: root.recording ? root.stop() : root.take("record-screen") }
    IpcHandler {
        target: "capture"
        function toggle(): void { root.toggle() }
        function region(): void { root.take("region") }
        function window(): void { root.take("window") }
        function screen(): void { root.take("screen") }
        function record(): void { root.recording ? root.stop() : root.take("record-screen") }
        function recordVoice(): void { root.recording ? root.stop() : root.take("record-screen-both") }
        function stop(): void { root.stop() }
        function colour(): void { root.take("colour") }
        function text(): void { root.take("text") }
        function code(): void { root.take("code") }
        function edit(file: string): void { root.edit(file) }
        function later(seconds: int): void { root.takeIn(seconds) }
    }

    // The whole screen after a few seconds: a notice says so and is gone before the shot.
    function takeIn(seconds) {
        const s = Math.max(2, Math.min(60, Math.round(seconds)))
        open = false
        countdown.interval = s * 1000
        countdown.restart()
        Quickshell.execDetached(["notify-send", "-a", "Screenshots", "-t", String(s * 1000 - 1200),
                                 "Screenshot in " + s + " seconds", "Open what you want in it."])
    }
    Timer {
        id: countdown
        onTriggered: root.take("screen")
    }

    // -- Mark up --
    property string marking: ""
    function edit(file) {
        if (file && /\.png$/i.test(file)) { open = false; marking = file; return }
        if (lastFile && /\.png$/i.test(lastFile)) { open = false; marking = lastFile; return }
        if (!newest.running) newest.running = true    // after a restart: the newest one in Screenshots
    }
    Process {
        id: newest
        command: ["reaper-shot", "last"]
        stdout: StdioCollector { id: newestOut }
        onExited: code => {
            const f = newestOut.text.trim()
            if (code === 0 && f) root.marking = f
            else Quickshell.execDetached(["notify-send", "-a", "Screenshots", "No screenshot to mark up yet", "Print takes one."])
        }
    }
    LazyLoader {
        active: root.marking !== ""
        PanelWindow {
            id: mwin
            screen: {
                const mon = Hyprland.focusedMonitor
                for (const s of Quickshell.screens) if (mon && s.name === mon.name) return s
                return Quickshell.screens[0]
            }
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-markup"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            Markup {
                id: markup
                anchors.fill: parent
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                file: root.marking
                animate: !Motion.reduced
                reveal: 0
                Component.onCompleted: { reveal = 1; forceActiveFocus(); Sound.play("open") }
                Behavior on reveal { NumberAnimation { duration: Motion.ms(170); easing.type: Easing.OutCubic } }
                onFinished: (path, copy) => {
                    if (copy) Quickshell.execDetached(["sh", "-c", "wl-copy --type image/png < \"$1\"", "sh", path])
                    Sound.play("shutter")
                    Reaper.cheer()
                    Quickshell.execDetached(["notify-send", "-a", "Screenshots", "-i", path, "-h", "string:image-path:" + path,
                                             copy ? "Marked up and copied" : "Marked up", "Kept as " + path.replace(/^.*\//, "")])
                    root.lastFile = path
                    root.marking = ""
                }
                onClosed: { Sound.play("close"); root.marking = "" }
            }
        }
    }

    // Whatever was picked waits for the panel to fade, so it isn't in the shot.
    property string pending: ""
    function take(id) {
        if (id === "stop") { stop(); open = false; return }
        if (id.startsWith("record") && recording) return
        pending = id
        open = false
        later.restart()
    }
    Timer {
        id: later
        interval: root.reveal > 0 ? 220 : 10
        onTriggered: {
            const id = root.pending
            if (id === "colour") {
                if (!picker.running) picker.running = true
            } else if (id === "text") {
                if (!reader.running) reader.running = true
            } else if (id === "code") {
                if (!scanner.running) scanner.running = true
            } else if (id.startsWith("record-")) {
                // record-screen, record-region, or either with "-mic" or "-both" for your voice.
                rec.command = ["reaper-shot", "record"].concat(id.slice(7).split("-"))
                rec.running = true
            } else if (!shot.running) {
                shot.command = ["reaper-shot", id]
                shot.running = true
            }
        }
    }
    // The colour under a click: reaper-shot copies it and shows a swatch.
    property string lastColour: ""
    Process {
        id: picker
        command: ["reaper-shot", "colour"]
        stdout: StdioCollector { id: pickerOut }
        onExited: code => { if (code === 0) { root.lastColour = pickerOut.text.trim(); Sound.play("shutter"); Reaper.glance() } }
    }
    // The words in a region: reaper-shot reads them (tesseract) and copies them.
    Process {
        id: reader
        command: ["reaper-shot", "text"]
        onExited: code => {
            if (code === 0) { Sound.play("shutter"); Reaper.glance() }
            else if (code === 3) Quickshell.execDetached(["notify-send", "-a", "Copy text", "Copying text needs tesseract",
                                                          "Install it with: sudo pacman -S tesseract tesseract-data-eng"])
        }
    }
    // A QR code or barcode in a region: reaper-shot reads it (zbar) and offers
    // what fits: open a link, join a Wi-Fi network, or the text copied.
    Process {
        id: scanner
        command: ["reaper-shot", "code"]
        onExited: code => {
            if (code === 0) { Sound.play("shutter"); Reaper.glance() }
            else if (code === 3) Quickshell.execDetached(["notify-send", "-a", "Scan a code", "Scanning a code needs zbar",
                                                          "Install it with: sudo pacman -S zbar"])
        }
    }
    function stop() { if (recording) Quickshell.execDetached(["reaper-shot", "stop"]) }

    Process {
        id: shot
        stdout: StdioCollector { id: shotOut }
        onExited: code => { if (code === 0) { root.lastFile = shotOut.text.trim(); Sound.play("shutter"); Reaper.cheer() } }
    }
    Process {
        id: rec
        stdout: SplitParser {
            onRead: line => {
                if (line.length === 0) return
                root.lastFile = line
                root.startedAt = Date.now()
                root.recordSecs = 0
                Sound.play("record")
            }
        }
        onExited: code => {
            root.recordSecs = 0
            if (root.startedAt === 0) {
                if (code === 3) Quickshell.execDetached(["notify-send", "-a", "Screen recording", "Recording needs wf-recorder",
                                                         "Install it with: sudo pacman -S wf-recorder"])
                return
            }
            root.startedAt = 0
            Sound.play("close")
            Quickshell.execDetached(["notify-send", "-a", "Screen recording", "Recording saved", "Kept in " + root.lastFile.replace(/\/[^/]*$/, "")])
        }
    }
    Timer {
        running: root.recording && root.startedAt > 0
        repeat: true; interval: 1000
        onTriggered: root.recordSecs = Math.round((Date.now() - root.startedAt) / 1000)
    }

    // Is wf-recorder there? Asked each time the panel opens, it's cheap.
    Process {
        id: has
        command: ["sh", "-c", "command -v wf-recorder"]
        onExited: code => root.canRecord = code === 0
    }
    onOpenChanged: if (open && !has.running) has.running = true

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
            color: "transparent"
            exclusionMode: ExclusionMode.Normal
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-capture"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: clickArea }
            Item { id: clickArea; width: root.open ? win.width : 0; height: root.open ? win.height : 0 }
            TapHandler { onTapped: root.open = false }

            CapturePanel {
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                x: Math.round((win.width - width) / 2)
                y: Math.round(win.height * 0.3)
                canRecord: root.canRecord
                recording: root.recording
                recordSecs: root.recordSecs
                reveal: root.reveal
                animate: !Motion.reduced
                Component.onCompleted: { selected = 0; forceActiveFocus() }
                onChosen: id => root.take(id)
                onClosed: root.open = false
            }
        }
    }
}
