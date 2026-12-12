// Reaper OS: the login slash. A full-screen overlay that the scythe cuts, then
// burns away, leaving the desktop. It never takes input and closes itself.
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: win
    signal finished()

    color: "transparent"
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "reaper-slash"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    // Empty input region: clicks and keys go straight to the desktop.
    mask: Region { width: 0; height: 0 }

    SlashEffect {
        id: slash
        anchors.fill: parent
    }

    SequentialAnimation {
        running: true
        PauseAnimation { duration: 600 }   // let the session draw underneath first
        NumberAnimation {
            target: slash
            property: "progress"
            from: 0
            to: 1
            duration: 2800
        }
        ScriptAction { script: win.finished() }
    }
}
