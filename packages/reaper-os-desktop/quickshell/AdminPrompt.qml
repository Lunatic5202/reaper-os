// The admin password prompt, in the graveyard's own look: when an app asks
// to act as the admin through Polkit (an update, the battery limit, a disk
// tool), this asks for the password over the desktop and hands it straight
// to Polkit. shell.qml builds it only when this quickshell has Polkit; once
// it's registered it leaves $XDG_RUNTIME_DIR/reaper-polkit, and without that
// file Hyprland starts hyprpolkitagent instead (hyprland.lua), so a prompt
// always appears.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Polkit

Scope {
    id: root
    readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR") || ""
    PolkitAgent {
        id: agent
        onIsRegisteredChanged: if (isRegistered && root.runtime) mark.setText("shell\n")
    }
    FileView {
        id: mark
        path: root.runtime + "/reaper-polkit"
        printErrors: false
        blockWrites: true
    }

    readonly property var flow: agent.flow
    readonly property bool open: agent.isActive && flow !== null
    property bool failed: false
    onFlowChanged: failed = false
    Connections {
        target: root.flow
        ignoreUnknownSignals: true
        function onAuthenticationFailed() { root.failed = true }
        function onIsResponseRequiredChanged() { if (root.flow && root.flow.isResponseRequired && panel.item) panel.item.panelItem.reset() }
    }

    property real reveal: open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Motion.ms(root.open ? 170 : 120); easing.type: root.open ? Easing.OutCubic : Easing.InCubic } }
    onOpenChanged: Sound.play(open ? "open" : "close")

    LazyLoader {
        id: panel
        active: root.open || root.reveal > 0
        PanelWindow {
            id: win
            property alias panelItem: box
            screen: {
                const m = Hyprland.focusedMonitor
                for (const s of Quickshell.screens) if (m && s.name === m.name) return s
                return Quickshell.screens[0]
            }
            anchors { top: true; bottom: true; left: true; right: true }
            color: Qt.rgba(0x0b / 255, 0x0a / 255, 0x0d / 255, 0.6 * root.reveal)
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-admin"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: clickArea }
            Item { id: clickArea; width: root.open ? win.width : 0; height: root.open ? win.height : 0 }

            AdminPanel {
                id: box
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                x: Math.round((win.width - width) / 2)
                y: Math.round(win.height * 0.3)
                reveal: root.reveal
                animate: !Motion.reduced
                message: root.flow ? root.flow.message : ""
                who: root.flow && root.flow.selectedIdentity ? root.flow.selectedIdentity.displayName : ""
                prompt: root.flow ? root.flow.inputPrompt : ""
                echo: root.flow ? root.flow.responseVisible : false
                note: root.flow ? root.flow.supplementaryMessage : ""
                noteIsError: root.flow ? root.flow.supplementaryIsError : false
                failed: root.failed
                waiting: !root.flow || !root.flow.isResponseRequired
                Component.onCompleted: reset()
                onSubmitted: text => { root.failed = false; if (root.flow) root.flow.submit(text) }
                onCancelled: if (root.flow) root.flow.cancelAuthenticationRequest()
            }
        }
    }
}
