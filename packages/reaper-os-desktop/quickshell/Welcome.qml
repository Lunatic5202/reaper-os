// The first-boot welcome: once, after the login slash, on the focused screen.
// It leaves ~/.local/state/reaper-os/welcomed behind so it doesn't come back;
// "> welcome" in the launcher shows it again. REAPER_NO_WELCOME=1 skips it.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: root
    property bool ready: false         // the shell sets this once the slash is done
    property bool open: false
    readonly property string mark: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/reaper-os/welcomed"
    property int seen: -1              // -1 not known yet, 0 no, 1 yes
    function show() { open = true }
    function finish() {
        open = false
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && touch "$1"', "sh", mark])
        seen = 1
    }

    Process {
        command: ["test", "-e", root.mark]
        running: true
        onExited: (code, status) => root.seen = code === 0 ? 1 : 0
    }
    readonly property bool due: ready && seen === 0 && Quickshell.env("REAPER_NO_WELCOME") !== "1"
    onDueChanged: if (due) settle.start()
    // A breath after the slash, so the desktop is there first.
    Timer { id: settle; interval: 1200; onTriggered: root.open = true }

    property real reveal: open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Motion.ms(root.open ? 420 : 200); easing.type: root.open ? Easing.OutCubic : Easing.InCubic } }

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
            color: Qt.rgba(0x0b / 255, 0x0a / 255, 0x0d / 255, 0.6 * root.reveal)
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-welcome"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: clickArea }
            Item { id: clickArea; width: root.open ? win.width : 0; height: root.open ? win.height : 0 }

            WelcomePanel {
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                x: Math.round((win.width - width) / 2)
                y: Math.round((win.height - height) / 2)
                reveal: root.reveal
                animate: !Motion.reduced
                reaperMeta: SceneFiles.sprites || reaperMeta
                modeSetting: Mode.setting
                soundOn: Sound.ui
                ambienceOn: Sound.ambience
                focus: true
                Component.onCompleted: { page = 0; forceActiveFocus() }
                onModeChosen: id => Mode.set(id)
                onSoundChosen: (ui, amb) => { Sound.set(ui, amb); if (ui) Sound.play("open") }
                onFinished: root.finish()
            }
        }
    }
}
