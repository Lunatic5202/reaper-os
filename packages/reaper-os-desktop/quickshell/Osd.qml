// Shows OsdPanel near the bottom of the focused screen for a moment when the
// volume changes or the microphone is muted (PipeWire), airplane mode switches, the touchpad goes off or on, or the screen's or keyboard's light changes (reaper-brightness tells
// it over Quickshell's IPC). Nothing runs while it's hidden.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire

Scope {
    id: root
    property bool shown: false
    // Quick settings shows the same levels itself; no popup while it's open.
    property bool suppressed: false
    property string kind: "volume"
    property real value: 0
    property bool muted: false
    // Ignore the first values PipeWire reports at login.
    property bool ready: false
    Timer { interval: 2000; running: true; onTriggered: root.ready = true }
    Timer { id: hide; interval: 1400; onTriggered: root.shown = false }
    property real reveal: shown ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Motion.ms(root.shown ? 140 : 260); easing.type: root.shown ? Easing.OutCubic : Easing.InQuad } }

    function show(kind, value, muted) {
        if (suppressed) return
        root.kind = kind
        root.value = value
        root.muted = muted
        root.shown = true
        hide.restart()
    }

    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: root.sink ? [root.sink] : [] }
    Connections {
        target: root.sink && root.sink.audio ? root.sink.audio : null
        function onVolumeChanged() { if (root.ready) root.show("volume", root.sink.audio.volume, root.sink.audio.muted) }
        function onMutedChanged() { if (root.ready) root.show("volume", root.sink.audio.volume, root.sink.audio.muted) }
    }

    // The microphone: just whether it's muted, so a mute key or Super+M
    // says plainly whether you can be heard.
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: root.source ? [root.source] : [] }
    Connections {
        target: root.source && root.source.audio ? root.source.audio : null
        function onMutedChanged() { if (root.ready) root.show("mic", root.source.audio.volume, root.source.audio.muted) }
    }

    // Airplane mode, from the key, quick settings or the launcher: which way
    // it went. The first read at login sets it without a popup.
    Connections {
        target: Airplane
        function onOnChanged() { if (root.ready && Airplane.ready) root.show("airplane", 0, Airplane.on) }
    }

    IpcHandler {
        target: "osd"
        function brightness(percent: int): void { root.show("brightness", percent / 100, false) }
        // reaper-brightness keys: the keyboard's own light.
        function keylight(percent: int): void { root.show("keylight", percent / 100, false) }
        // reaper-settings touchpad, from the touchpad key or Settings.
        function touchpad(on: bool): void { root.show("touchpad", 0, !on) }
        // reaper-rotate lock|unlock: a 2-in-1's screen held or free to turn.
        function rotation(locked: bool): void { root.show("rotation", 0, locked) }
        // reaper-lockkeys: Caps Lock (caps) or Num Lock (num), on or off.
        function lockkey(which: string, on: bool): void { if (which === "caps" || which === "num") root.show(which, 0, !on) }
    }

    LazyLoader {
        active: root.shown || root.reveal > 0
        PanelWindow {
            id: win
            screen: {
                const m = Hyprland.focusedMonitor
                for (const s of Quickshell.screens) if (m && s.name === m.name) return s
                return Quickshell.screens[0]
            }
            anchors { bottom: true }
            margins { bottom: 72 }
            implicitWidth: panel.width
            implicitHeight: panel.height
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-osd"
            mask: Region {}
            OsdPanel {
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                id: panel
                kind: root.kind
                value: root.value
                muted: root.muted
                reveal: root.reveal
                animate: !Motion.reduced
            }
        }
    }
}
