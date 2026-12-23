// Reaper OS desktop layer: the living wallpaper and the pixel top bar on every
// screen, the app launcher, quick settings, the power menu, the volume and brightness popup,
// the pixel notifications, the dashboard, clipboard history, emoji, quick notes, screenshots and recording, the window overview, the lock screen, the key sheet, the first-boot welcome, the sounds,
// the settings window, the installer window on the live USB,
// and the slash that opens the session once per
// login (reaper-desktop decides).
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root
    // The night light starts with the session (it reads its own setting).
    readonly property bool nightLight: NightLight.active
    // Power saver at 20% on battery, a warning at 10%.
    readonly property bool batterySaver: BatterySaver.enabled
    // Keeps the list of open apps and offers last session's back (Resume.qml).
    readonly property bool resume: Resume.enabled
    // Watches for Wi-Fi that wants you to sign in first (Portal.qml).
    readonly property bool wifiPortal: Portal.caught
    // Says when memory is nearly gone, and which app holds the most (Memory.qml).
    readonly property bool memoryLow: Memory.low
    // Keys on the screen for a touchscreen (Osk.qml), from quick settings or the launcher.
    readonly property bool oskOpen: Osk.open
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
            // Settings > Screens can leave a screen without the bar.
            visible: Look.screenBar(modelData.name)
            onLauncherRequested: launcher.toggle()
            onSessionRequested: session.toggle()
            onSettingsRequested: settings.toggle()
            onDashboardRequested: dashboard.toggle()
            recording: capture.recording
            recordSecs: capture.recordSecs
            onStopRecordingRequested: capture.stop()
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
        onKeysRequested: keys.open = true
        onWelcomeRequested: welcome.show()
        onInstallRequested: installer.show()
        onSettingsRequested: prefs.show("")
        onAboutRequested: prefs.show("about")
        onStartupRequested: prefs.show("startup")
        onPrintersRequested: prefs.show("printers")
        onWifiCodeRequested: prefs.show("wificode")
        live: installer.live
        onOpenChanged: { if (open) Reaper.glance(); Sound.play(open ? "open" : "close") }
    }

    SessionMenu { id: session; onOpenChanged: Sound.play(open ? "open" : "close") }

    LockScreen {}

    // The admin password prompt in the graveyard's look (AdminPrompt.qml),
    // built only when this quickshell has Polkit; without it, Hyprland starts
    // hyprpolkitagent and that asks instead.
    Scope {
        id: admin
        Component.onCompleted: {
            const c = Qt.createComponent("AdminPrompt.qml")
            if (c.status === Component.Ready) c.createObject(admin)
            else console.warn("admin prompt: hyprpolkitagent asks instead: " + c.errorString())
        }
    }
    // Headphones' and earbuds' battery (Gear.qml), when quickshell has Bluetooth.
    Scope {
        id: gear
        Component.onCompleted: {
            const c = Qt.createComponent("BtBattery.qml")
            if (c.status === Component.Ready) c.createObject(gear)
            else console.warn("bluetooth battery: not shown: " + c.errorString())
        }
    }

    QuickSettings {
        id: settings
        onMoreRequested: page => prefs.show(page)
        onOpenChanged: { if (open) Reaper.glance(); Sound.play(open ? "open" : "close") }
    }

    // The time, a calendar, the music and this session's notifications (Super+D).
    Dashboard { id: dashboard; onOpenChanged: { if (open) Reaper.glance(); Sound.play(open ? "open" : "close") } }

    Clipboard { onOpenChanged: Sound.play(open ? "open" : "close") }
    // The apps you're running by CPU and memory, and ending one (Ctrl+Shift+Esc).
    Busy { onOpenChanged: Sound.play(open ? "open" : "close") }
    Emoji { onOpenChanged: Sound.play(open ? "open" : "close") }
    // One page of notes, always there (Super+N).
    Notes { onOpenChanged: { if (open) Reaper.glance(); Sound.play(open ? "open" : "close") } }

    // Every open window at a glance (Super+Tab).
    Overview { onOpenChanged: Sound.play(open ? "open" : "close") }

    // Screenshots and screen recording (Print, Super+Shift+S, Super+Shift+R).
    Capture { id: capture; onOpenChanged: Sound.play(open ? "open" : "close") }

    KeySheet { id: keys; onOpenChanged: Sound.play(open ? "open" : "close") }

    // Once, the first time you log in: who he is, day or night, the keys, sound.
    Welcome { id: welcome; ready: root.slashDone }

    // On the live USB only: install Reaper OS with the mouse (Super+I).
    Installer {
        id: installer
        // Wi-Fi from the installer: the Settings window, then the installer again.
        onWifiRequested: { prefs.after = () => installer.show(); prefs.show("wifi") }
    }

    // Wi-Fi, Bluetooth, screens and the keyboard (Super+comma).
    SettingsWindow { id: prefs; onOpenChanged: Sound.play(open ? "open" : "close") }

    Osd { suppressed: settings.open }

    // A game went fullscreen: the reaper wishes you good hunting (GameMode.qml).
    GameCutIn {}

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
