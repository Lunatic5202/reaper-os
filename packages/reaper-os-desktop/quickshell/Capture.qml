// Screenshots and screen recording.
//   Print          a region (drag over it; Esc cancels)
//   Shift+Print    the whole screen
//   Super+Shift+S  the capture panel: region, window, screen, or record
//   Super+Shift+R  record the screen, or stop the recording
// Also `qs ipc call capture region|window|screen|record|stop|toggle`.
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
    GlobalShortcut { appid: "reaper"; name: "record"; description: "Record the screen, or stop recording"; onPressed: root.recording ? root.stop() : root.take("record-screen") }
    IpcHandler {
        target: "capture"
        function toggle(): void { root.toggle() }
        function region(): void { root.take("region") }
        function window(): void { root.take("window") }
        function screen(): void { root.take("screen") }
        function record(): void { root.recording ? root.stop() : root.take("record-screen") }
        function stop(): void { root.stop() }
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
            if (id.startsWith("record-")) {
                rec.command = ["reaper-shot", "record", id.slice(7)]
                rec.running = true
            } else if (!shot.running) {
                shot.command = ["reaper-shot", id]
                shot.running = true
            }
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
