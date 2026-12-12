// Reaper OS desktop layer: the living wallpaper and the pixel top bar on every
// screen, the app launcher, quick settings, the power menu, the volume and brightness popup,
// the pixel notifications, and the slash that opens the session once per
// login (reaper-desktop decides).
import QtQuick
import Quickshell

ShellRoot {
    id: root
    property bool slashDone: Quickshell.env("REAPER_NO_SLASH") === "1" || Motion.reduced

    Variants {
        model: Quickshell.screens
        Wallpaper {
            required property var modelData
            screen: modelData
        }
    }

    Variants {
        model: Quickshell.screens
        Bar {
            required property var modelData
            screen: modelData
            onLauncherRequested: launcher.toggle()
            onSessionRequested: session.toggle()
            onSettingsRequested: settings.toggle()
        }
    }

    Launcher {
        id: launcher
        onSessionRequested: session.open = true
    }

    SessionMenu { id: session }

    QuickSettings { id: settings }

    Osd { suppressed: settings.open }

    Notifications {}

    Variants {
        model: root.slashDone ? [] : Quickshell.screens
        Slash {
            required property var modelData
            screen: modelData
            onFinished: root.slashDone = true
        }
    }
}
