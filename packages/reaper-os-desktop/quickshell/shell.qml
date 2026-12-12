// Reaper OS desktop layer: the living wallpaper and the pixel top bar on every
// screen, the app launcher, quick settings, the power menu, the volume and brightness popup,
// the pixel notifications, the lock screen, and the slash that opens the session once per
// login (reaper-desktop decides).
import QtQuick
import Quickshell
import Quickshell.Io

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

    // hypridle tells the reaper when you've gone and come back.
    IpcHandler {
        target: "reaper"
        function doze(): void { Reaper.doze() }
        function wake(): void { Reaper.wake() }
    }

    Launcher {
        id: launcher
        onSessionRequested: session.open = true
        onOpenChanged: if (open) Reaper.glance()
    }

    SessionMenu { id: session }

    LockScreen {}

    QuickSettings { id: settings; onOpenChanged: if (open) Reaper.glance() }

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
