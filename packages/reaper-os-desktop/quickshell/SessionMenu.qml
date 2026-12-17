// The power menu: Super+Escape (Hyprland's global shortcut reaper:session),
// a right click on the reaper's hood in the bar, or "> power" in the launcher.
// The stones rise in over 320 ms; when you choose, they sink back first and
// then it acts, so you see what you picked. REAPER_REDUCED_MOTION=1 skips both.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io

Scope {
    id: root
    property bool open: false
    function toggle() { open = !open }

    // What this computer can do: logind's answer, read at login and each
    // time the menu opens (a swap file can come or go, a laptop can be docked).
    // After a kernel update, hibernate waits for a restart: the new kernel
    // can't take back memory the old one saved, so it would start afresh.
    property bool canSleep: true
    property bool canHibernate: false
    Process {
        id: can
        command: ["sh", "-c", "for w in CanSuspend CanHibernate; do busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager $w 2>/dev/null || echo none; done; [ -d /usr/lib/modules/$(uname -r) ] || echo kernel-updated"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n")
                root.canSleep = (l[0] || "").indexOf('"yes"') >= 0 || (l[0] || "") === "none"
                root.canHibernate = (l[1] || "").indexOf('"yes"') >= 0 && l.indexOf("kernel-updated") < 0
            }
        }
    }
    Component.onCompleted: can.running = true
    onOpenChanged: if (open && !can.running) can.running = true

    property real reveal: open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Motion.ms(root.open ? 320 : 180); easing.type: root.open ? Easing.OutCubic : Easing.InCubic } }
    // What to do once the stones have sunk.
    property string pending: ""
    onRevealChanged: if (reveal === 0 && pending !== "") { const id = pending; pending = ""; act(id) }

    GlobalShortcut {
        appid: "reaper"
        name: "session"
        description: "Open the Reaper OS power menu"
        onPressed: root.toggle()
    }

    function run(id) {
        pending = id
        open = false
        if (reveal === 0) { pending = ""; act(id) }
    }
    function act(id) {
        // The apps open now, for the next session to offer back.
        if (id === "logout" || id === "restart" || id === "poweroff") Resume.keep()
        if (id === "lock") Quickshell.execDetached(["reaper-lock"])
        else if (id === "logout") Hyprland.dispatch("hl.dsp.exit()")
        else if (id === "restart") Quickshell.execDetached(["systemctl", "reboot"])
        else if (id === "poweroff") Quickshell.execDetached(["systemctl", "poweroff"])
        // The lock comes up first either way (hypridle's before_sleep_cmd).
        else if (id === "sleep") Quickshell.execDetached(["reaper-idle", "suspend"])
        else if (id === "hibernate") Quickshell.execDetached(["systemctl", "hibernate"])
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
            color: Qt.rgba(0x0b / 255, 0x0a / 255, 0x0d / 255, 0.75 * root.reveal)
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-session"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: clickArea }
            Item { id: clickArea; width: root.open ? win.width : 0; height: root.open ? win.height : 0 }

            TapHandler { onTapped: root.open = false }

            SessionPanel {
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                x: Math.round((win.width - width) / 2)
                y: Math.round((win.height - height) / 2)
                reveal: root.reveal
                canSleep: root.canSleep
                canHibernate: root.canHibernate
                animate: !Motion.reduced
                focus: true
                Component.onCompleted: forceActiveFocus()
                onChosen: id => root.run(id)
                onClosed: root.open = false
                TapHandler {}
            }
        }
    }
}
