// The top bar's face, in pixel art two screen pixels to the art pixel. Left:
// the reaper's head (opens the launcher; a right click opens the power menu) and one candle per workspace, lit for
// the one you're on, smouldering where windows wait, out where it's empty.
// Middle: the day and the time. Right: the tray's apps, the sun or the moon (tap to switch
// between following the clock, day and night), waiting updates, sound,
// network and battery; tap network or battery for quick settings. Its lower edge hangs torn, like the reaper's cloak.
// Pure QtQuick, fed by Bar.qml, so it can be previewed without Quickshell.
import QtQuick
import "addon.js" as A

Item {
    id: bar
    // Fonts and text size from Look.qml, through the window that holds
    // this; plain monospace when it is shown on its own.
    property string fontFamily: "monospace"
    property real fontScale: 1
    property string timeFormat: "hh:mm"     // or "h:mm AP" for a 12-hour clock
    property string titleFamily: fontFamily
    property real titleScale: fontScale
    // Pixel fonts have no bold, and a made-up one smears them.
    property bool fontBold: true
    property string dir: "/usr/share/reaper-os/bar"
    property string iconDir: "/usr/share/icons/hicolor/16x16/apps"
    property int workspaceCount: 5
    property int activeWorkspace: 1
    property var occupied: []          // workspace ids with windows
    property var urgent: []            // workspace ids with a window asking for you
    property date now: new Date()
    property real battery: -1          // percent, -1 when there's no battery
    property bool charging: false
    property bool online: true
    property real volume: 0.5          // 0..1
    property bool muted: false
    property int updates: 0
    property bool animate: true
    property bool day: false
    property string modeSetting: "auto"  // auto | day | night
    property int unseen: 0                  // notifications since the dashboard was opened
    property bool recording: false          // the screen is being recorded
    property int recordSecs: 0
    property var tray: []                   // [{ icon, title }]: apps that sit in the tray
    property string music: ""               // "title · artist" of the player that's on, "" for none
    property bool musicPlaying: false
    property int hourglassLeft: -1          // seconds left on the hourglass, -1 when it isn't running
    property real hourglassProgress: 0      // 0 just turned .. 1 run out
    property bool hourglassFocus: false     // turned for focus: a lantern burning down instead
    property bool quiet: false              // quiet mode on: the bell shows, a click ends it
    // Who is listening or watching right now: apps using the microphone or a
    // camera, and whether the screen is being shared. Names show on hover.
    property var micApps: []
    property var cameraApps: []
    property bool screenShared: false
    property var vpnOn: []                 // the VPNs switched on, by name
    property string hotspotOn: ""          // the hotspot's name while it's on
    property bool airplaneOn: false        // every radio off
    property int quietHeld: 0               // notifications held back meanwhile
    property string quietUntil: ""          // "14:30" when it was turned on for a while
    property string phoneName: ""           // the paired phone in reach (KDE Connect), "" for none
    property int phoneBattery: -1           // its charge in percent, -1 unknown
    property bool phoneCharging: false
    property string layout: ""              // the keyboard layout in use, "US", only when there is more than one
    property var addons: []                 // [{ name, barUrl }]: your add-ons' bar widgets (Addons.qml)
    signal workspaceClicked(int id)
    signal modeClicked()
    signal launcherClicked()
    signal sessionClicked()
    signal volumeScrolled(real delta)
    signal workspaceScrolled(int delta)
    signal muteClicked()
    signal settingsClicked()
    signal clockClicked()
    signal recordClicked()
    signal hourglassClicked()
    signal quietClicked()
    signal phoneClicked()
    signal layoutClicked()
    signal addonClicked(string name)       // an add-on asked for its panel
    signal musicClicked(int button)         // left: play or pause; right: the next one
    signal trayClicked(int index, int button, real x, real y)   // x, y: where to open its menu, in the bar

    // Wheels and touchpads send many small steps; act once per notch.
    function notches(acc, delta) {
        const sum = acc + delta
        const n = sum >= 120 ? Math.floor(sum / 120) : sum <= -120 ? -Math.floor(-sum / 120) : 0
        return { n: n, rest: sum - n * 120 }
    }
    property real wsWheel: 0
    property real volWheel: 0

    // Screen pixels per art pixel: 2, or with fractional scaling the nearest
    // whole number of real pixels (3 at 125%), so every pixel stays even.
    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    // What an add-on's bar widget is given (addon.js binds the ones it declares).
    QtObject {
        id: api
        readonly property string fontFamily: bar.fontFamily
        readonly property string titleFamily: bar.titleFamily
        readonly property real fontScale: bar.fontScale
        readonly property bool fontBold: bar.fontBold
        readonly property real pixel: bar.k
        readonly property int barHeight: bar.bodyH
        readonly property bool animate: bar.animate
        readonly property var colors: ({ ink: "#0b0a0d", night: "#131217", stone: "#3b3533", slate: "#2f3641",
                                          dim: "#ab9a8c", bone: "#cdb89c", cream: "#ebcfb1", ochre: "#bd8e59",
                                          rust: "#c7582e", ember: "#e8803f" })
    }
    readonly property real bodyH: 16 * k
    implicitHeight: bodyH + 4 * k

    // Body and hem. The body ends in a ledge of dark stone, and iron plates
    // with two rivets each pin the ledge at even spaces, under the cloth.
    Rectangle { width: parent.width; height: bar.bodyH; color: "#131217" }
    Rectangle { y: bar.bodyH - 2 * bar.k; width: parent.width; height: bar.k; color: "#3b3533" }
    Rectangle { y: bar.bodyH - bar.k; width: parent.width; height: bar.k; color: "#1b1b21" }
    Repeater {
        model: Math.ceil(bar.width / (160 * bar.k))
        Item {
            required property int index
            x: (index * 160 + 48) * bar.k; y: bar.bodyH - 3 * bar.k
            width: 6 * bar.k; height: 3 * bar.k
            Rectangle { anchors.fill: parent; color: "#2f3641" }
            Rectangle { width: bar.k; height: parent.height; color: "#4d535d" }
            Rectangle { x: 5 * bar.k; width: bar.k; height: parent.height; color: "#1b1b21" }
            Rectangle { x: bar.k; y: bar.k; width: bar.k; height: bar.k; color: "#7a7c81" }
            Rectangle { x: 4 * bar.k; y: bar.k; width: bar.k; height: bar.k; color: "#7a7c81" }
        }
    }
    Row {
        y: bar.bodyH
        Repeater {
            model: Math.ceil(bar.width / (32 * bar.k))
            Image {
                source: "file://" + bar.dir + "/hem.png"
                smooth: false
                width: 32 * bar.k; height: 5 * bar.k
            }
        }
    }

    // One clock for the flame, running only while it's needed.
    property int flameFrame: 0
    Timer {
        interval: 160
        repeat: true
        running: bar.animate && bar.visible
        onTriggered: bar.flameFrame = (bar.flameFrame + 1) % 4
    }

    // -- left: the reaper and the candles --
    Row {
        id: leftRow
        x: 4 * bar.k
        height: bar.bodyH
        spacing: 3 * bar.k
        Image {
            anchors.verticalCenter: parent.verticalCenter
            // Pressed, the hood dips an art pixel.
            anchors.verticalCenterOffset: hoodTap.pressed || hoodMenu.pressed ? bar.k : 0
            source: "file://" + bar.iconDir + "/reaper-os.png"
            smooth: false
            width: 16 * bar.k * 0.75; height: width
            sourceSize: Qt.size(16, 16)
            TapHandler { id: hoodTap; onTapped: bar.launcherClicked() }
            TapHandler { id: hoodMenu; acceptedButtons: Qt.RightButton; onTapped: bar.sessionClicked() }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }
        Item { width: bar.k; height: 1 }
        Repeater {
            model: bar.workspaceCount
            Item {
                id: slot
                required property int index
                readonly property int wsId: index + 1
                readonly property bool active: wsId === bar.activeWorkspace
                readonly property bool busy: bar.occupied.indexOf(wsId) >= 0
                // A window there asks for you (a link opened in the browser,
                // a call): its candle lights and bobs until you go there.
                readonly property bool calling: !active && bar.urgent.indexOf(wsId) >= 0
                width: 7 * bar.k
                height: bar.bodyH
                clip: true
                Item {
                    // A candle under the pointer lifts an art pixel.
                    y: slotHover.hovered || (slot.calling && bar.flameFrame < 2) ? 0 : bar.k
                    width: 7 * bar.k; height: 14 * bar.k
                    clip: true
                    Image {
                        objectName: "candle-" + slot.wsId
                        smooth: false
                        source: "file://" + bar.dir + (slot.active || slot.calling ? "/candle-lit.png"
                                                      : slot.busy ? "/candle-ember.png" : "/candle-out.png")
                        width: sourceSize.width * bar.k
                        height: sourceSize.height * bar.k
                        x: slot.active || slot.calling ? -bar.flameFrame * 7 * bar.k : 0
                    }
                }
                TapHandler { onTapped: bar.workspaceClicked(slot.wsId) }
                HoverHandler { id: slotHover; cursorShape: Qt.PointingHandCursor }
                WheelHandler {
                    onWheel: event => {
                        const r = bar.notches(bar.wsWheel, -event.angleDelta.y)
                        bar.wsWheel = r.rest
                        if (r.n !== 0) bar.workspaceScrolled(r.n)
                    }
                }
            }
        }
        Item { width: 4 * bar.k; height: 1; visible: musicRow.visible }
        Row {  // what's playing: a note and the song, dim while paused
            id: musicRow
            objectName: "music"
            // Room up to the clock; on a narrow screen the song steps aside.
            readonly property real room: clockRow.x - leftRow.x - x - 22 * bar.k
            visible: bar.music.length > 0 && room > 40 * bar.k
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3 * bar.k
            opacity: bar.musicPlaying ? 1 : 0.55
            HoverHandler { id: musicHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: bar.musicClicked(Qt.LeftButton) }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: bar.musicClicked(Qt.RightButton) }
            Image {
                anchors.verticalCenter: parent.verticalCenter
                source: "file://" + bar.dir + "/note.png"
                smooth: false
                width: 7 * bar.k; height: 8 * bar.k
            }
            Text {
                objectName: "music-text"
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, Math.min(implicitWidth, 110 * bar.k, musicRow.room))
                elide: Text.ElideRight
                text: bar.music
                color: musicHover.hovered ? "#ebcfb1" : "#87776d"
                font.family: bar.fontFamily; font.pixelSize: Math.round(11 * bar.fontScale)
                renderType: Text.NativeRendering
            }
        }
    }

    // -- middle: day and time; a click opens the dashboard. An ember dot
    // after the time: notifications came in since it was last opened.
    Row {
        id: clockRow
        objectName: "clock"
        anchors.horizontalCenter: parent.horizontalCenter
        height: bar.bodyH
        spacing: 4 * bar.k
        TapHandler { onTapped: bar.clockClicked() }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(bar.now, "ddd d MMM").toUpperCase()
            color: "#87776d"
            font.family: bar.fontFamily; font.pixelSize: Math.round(11 * bar.fontScale); font.letterSpacing: 1
            renderType: Text.NativeRendering
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(bar.now, bar.timeFormat)
            color: "#ebcfb1"
            font.family: bar.fontFamily; font.pixelSize: Math.round(14 * bar.fontScale); font.bold: bar.fontBold
            renderType: Text.NativeRendering
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: bar.unseen > 0
            width: 2 * bar.k; height: 2 * bar.k
            color: "#c7582e"
        }
    }

    // -- right: updates, sound, network, battery --
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 5 * bar.k
        height: bar.bodyH
        spacing: 6 * bar.k

        Row {  // the tray: apps that live there (chat, game launchers, sync), drawn
               // small and crisp, then a thin seam before the reaper's own signs
            id: trayRow
            objectName: "tray"
            visible: bar.tray.length > 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4 * bar.k
            Repeater {
                model: bar.tray
                Item {
                    id: traySlot
                    required property var modelData
                    required property int index
                    objectName: "tray-" + index
                    width: 8 * bar.k; height: 8 * bar.k
                    Image {
                        // An art pixel up while the pointer is on it, like the candles.
                        y: hover.hovered ? -bar.k : 0
                        width: parent.width; height: parent.height
                        source: traySlot.modelData.icon || ""
                        sourceSize: Qt.size(16, 16)
                        smooth: false
                        opacity: hover.hovered ? 1 : 0.85
                    }
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        onClicked: mouse => {
                            const at = traySlot.mapToItem(bar, 0, bar.bodyH)
                            bar.trayClicked(traySlot.index, mouse.button, at.x, bar.bodyH)
                        }
                    }
                }
            }
            Rectangle { width: bar.k; height: 8 * bar.k; color: "#3a3a44"; anchors.verticalCenter: parent.verticalCenter }
        }

        Row {  // your add-ons, each in its own slot; one that fails to load just isn't shown
            objectName: "addons"
            visible: bar.addons.length > 0
            height: bar.bodyH
            spacing: 6 * bar.k
            Repeater {
                model: bar.addons
                Loader {
                    required property var modelData
                    objectName: "addon-" + modelData.name
                    height: bar.bodyH
                    source: modelData.barUrl
                    onLoaded: {
                        A.give(item, api)
                        A.on(item, "panelRequested", () => bar.addonClicked(modelData.name))
                    }
                    onStatusChanged: if (status === Loader.Error) console.warn("add-on bar widget failed:", modelData.name)
                }
            }
        }

        Text {  // the keyboard layout, with more than one set up; a click switches (Alt+Shift does too)
            objectName: "layout"
            visible: bar.layout.length > 0
            anchors.verticalCenter: parent.verticalCenter
            text: bar.layout
            color: lyHover.hovered ? "#ebcfb1" : "#ab9a8c"
            font.family: bar.fontFamily; font.pixelSize: Math.round(11 * bar.fontScale); font.bold: bar.fontBold
            renderType: Text.NativeRendering
            HoverHandler { id: lyHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: bar.layoutClicked() }
        }

        Row {  // recording: a blinking ember dot and how long; a click stops it
            id: recRow
            objectName: "recording"
            visible: bar.recording
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3 * bar.k
            property bool on: true
            Timer { running: bar.animate && bar.recording; repeat: true; interval: 500; onTriggered: recRow.on = !recRow.on }
            TapHandler { onTapped: bar.recordClicked() }
            Image {
                anchors.verticalCenter: parent.verticalCenter
                source: "file://" + bar.dir + "/rec.png"
                smooth: false
                width: 7 * bar.k; height: 7 * bar.k
                opacity: recRow.on ? 1 : 0.35
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Math.floor(bar.recordSecs / 60) + ":" + String(bar.recordSecs % 60).padStart(2, "0")
                color: "#e8803f"
                font.family: bar.fontFamily; font.pixelSize: Math.round(11 * bar.fontScale); font.bold: bar.fontBold
                renderType: Text.NativeRendering
            }
        }

        Row {  // the phone in reach: a handset and its battery; hover shows its name, a click opens KDE Connect
            objectName: "phone"
            visible: bar.phoneName.length > 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3 * bar.k
            HoverHandler { id: phHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: bar.phoneClicked() }
            Image {
                anchors.verticalCenter: parent.verticalCenter
                source: "file://" + bar.dir + "/phone.png"
                smooth: false
                width: 5 * bar.k; height: 8 * bar.k
            }
            Text {
                objectName: "phone-battery"
                anchors.verticalCenter: parent.verticalCenter
                visible: phHover.hovered || bar.phoneBattery >= 0
                text: phHover.hovered ? bar.phoneName
                    : bar.phoneBattery + "%" + (bar.phoneCharging ? "+" : "")
                color: !phHover.hovered && bar.phoneBattery >= 0 && bar.phoneBattery < 20 && !bar.phoneCharging ? "#e8803f" : "#dcb57e"
                font.family: bar.fontFamily; font.pixelSize: Math.round(11 * bar.fontScale); font.bold: bar.fontBold
                renderType: Text.NativeRendering
            }
        }

        Row {  // in use: the microphone, a camera, the screen shared, a VPN; airplane mode; who or which, on hover
            objectName: "privacy"
            visible: bar.micApps.length > 0 || bar.cameraApps.length > 0 || bar.screenShared || bar.vpnOn.length > 0 || bar.hotspotOn !== "" || bar.airplaneOn
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3 * bar.k
            HoverHandler { id: pvHover }
            Image {
                objectName: "privacy-airplane"
                visible: bar.airplaneOn
                anchors.verticalCenter: parent.verticalCenter
                source: "file://" + bar.dir + "/plane.png"
                smooth: false
                width: 9 * bar.k; height: 7 * bar.k
            }
            Image {
                objectName: "privacy-hotspot"
                visible: bar.hotspotOn !== ""
                anchors.verticalCenter: parent.verticalCenter
                source: "file://" + bar.dir + "/beam.png"
                smooth: false
                width: 9 * bar.k; height: 7 * bar.k
            }
            Image {
                objectName: "privacy-vpn"
                visible: bar.vpnOn.length > 0
                anchors.verticalCenter: parent.verticalCenter
                source: "file://" + bar.dir + "/key.png"
                smooth: false
                width: 9 * bar.k; height: 7 * bar.k
            }
            Image {
                objectName: "privacy-screen"
                visible: bar.screenShared
                anchors.verticalCenter: parent.verticalCenter
                source: "file://" + bar.dir + "/screen.png"
                smooth: false
                width: 9 * bar.k; height: 7 * bar.k
            }
            Image {
                objectName: "privacy-camera"
                visible: bar.cameraApps.length > 0
                anchors.verticalCenter: parent.verticalCenter
                source: "file://" + bar.dir + "/eye.png"
                smooth: false
                width: 9 * bar.k; height: 7 * bar.k
            }
            Image {
                objectName: "privacy-mic"
                visible: bar.micApps.length > 0
                anchors.verticalCenter: parent.verticalCenter
                source: "file://" + bar.dir + "/mic.png"
                smooth: false
                width: 7 * bar.k; height: 8 * bar.k
            }
            Text {
                objectName: "privacy-label"
                anchors.verticalCenter: parent.verticalCenter
                visible: pvHover.hovered
                text: {
                    const say = []
                    if (bar.airplaneOn) say.push("airplane mode")
                    if (bar.hotspotOn) say.push("sharing your internet as " + bar.hotspotOn)
                    if (bar.vpnOn.length) say.push("VPN: " + bar.vpnOn.join(", "))
                    if (bar.screenShared) say.push("screen shared, notifications held")
                    if (bar.cameraApps.length) say.push("camera: " + bar.cameraApps.join(", "))
                    if (bar.micApps.length) say.push("mic: " + bar.micApps.join(", "))
                    return say.join(" · ")
                }
                color: "#e8803f"
                font.family: bar.fontFamily; font.pixelSize: Math.round(11 * bar.fontScale); font.bold: bar.fontBold
                renderType: Text.NativeRendering
            }
        }

        Row {  // the hourglass: its sand running down and the time left; a click stops it
            id: hgRow
            objectName: "hourglass"
            visible: bar.hourglassLeft >= 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3 * bar.k
            HoverHandler { id: hgHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: bar.hourglassClicked() }
            Image {
                anchors.verticalCenter: parent.verticalCenter
                source: "file://" + bar.dir + (bar.hourglassFocus ? "/focus-" : "/hourglass-") + Math.min(3, Math.floor(bar.hourglassProgress * 4)) + ".png"
                smooth: false
                width: 7 * bar.k; height: 9 * bar.k
            }
            Text {
                objectName: "hourglass-left"
                anchors.verticalCenter: parent.verticalCenter
                readonly property int s: Math.max(0, bar.hourglassLeft)
                text: hgHover.hovered ? "stop"
                    : s >= 3600 ? Math.floor(s / 3600) + "h" + String(Math.floor(s % 3600 / 60)).padStart(2, "0")
                    : s >= 60 ? Math.ceil(s / 60) + "m" : s + "s"
                color: hgHover.hovered ? "#e8803f" : "#dcb57e"
                font.family: bar.fontFamily; font.pixelSize: Math.round(11 * bar.fontScale); font.bold: bar.fontBold
                renderType: Text.NativeRendering
            }
        }

        Row {  // quiet mode: the bell, how many it held or when it ends; a click ends it
            objectName: "quiet"
            visible: bar.quiet
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3 * bar.k
            HoverHandler { id: qHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: bar.quietClicked() }
            Image {
                anchors.verticalCenter: parent.verticalCenter
                source: "file://" + bar.dir + "/bell.png"
                smooth: false
                width: 7 * bar.k; height: 8 * bar.k
            }
            Text {
                objectName: "quiet-label"
                anchors.verticalCenter: parent.verticalCenter
                text: qHover.hovered ? "end" : bar.quietHeld > 0 ? String(bar.quietHeld) : bar.quietUntil
                visible: text !== ""
                color: qHover.hovered ? "#e8803f" : "#dcb57e"
                font.family: bar.fontFamily; font.pixelSize: Math.round(11 * bar.fontScale); font.bold: bar.fontBold
                renderType: Text.NativeRendering
            }
        }

        Item {  // day or night: the sun or the moon; a short line under it when it's pinned, not following the clock
            anchors.verticalCenter: parent.verticalCenter
            width: 7 * bar.k; height: 9 * bar.k
            Image {
                source: "file://" + bar.dir + (bar.day ? "/sun.png" : "/moon.png")
                smooth: false
                width: 7 * bar.k; height: 7 * bar.k
            }
            Rectangle {
                visible: bar.modeSetting !== "auto"
                x: 2 * bar.k; y: 8 * bar.k
                width: 3 * bar.k; height: bar.k
                color: "#bd8e59"
            }
            TapHandler { onTapped: bar.modeClicked() }
        }

        Row {   // waiting updates: a small scroll and the count
            visible: bar.updates > 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2 * bar.k
            Image {
                anchors.verticalCenter: parent.verticalCenter
                source: "file://" + bar.dir + "/scroll.png"
                smooth: false
                width: 8 * bar.k; height: 7 * bar.k
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: bar.updates
                color: "#bd8e59"
                font.family: bar.fontFamily; font.pixelSize: Math.round(12 * bar.fontScale); font.bold: bar.fontBold
                renderType: Text.NativeRendering
            }
        }

        Item {  // sound: a speaker and up to three pixel waves, or a rust x when muted
            anchors.verticalCenter: parent.verticalCenter
            width: 12 * bar.k; height: 7 * bar.k
            Image {
                source: "file://" + bar.dir + "/speaker.png"
                smooth: false
                width: 5 * bar.k; height: 7 * bar.k
            }
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    visible: !bar.muted && bar.volume > index / 3 + 0.01
                    x: (6 + index * 2) * bar.k
                    y: (2 - index) * bar.k
                    width: bar.k
                    height: (3 + index * 2) * bar.k
                    color: "#ebcfb1"
                }
            }
            Item {
                visible: bar.muted
                x: 7 * bar.k; y: 2 * bar.k
                Repeater {
                    model: 3
                    Item {
                        required property int index
                        Rectangle { x: index * bar.k; y: index * bar.k; width: bar.k; height: bar.k; color: "#c7582e" }
                        Rectangle { x: (2 - index) * bar.k; y: index * bar.k; width: bar.k; height: bar.k; color: "#c7582e" }
                    }
                }
            }
            WheelHandler {
                onWheel: event => {
                    const r = bar.notches(bar.volWheel, event.angleDelta.y)
                    bar.volWheel = r.rest
                    if (r.n !== 0) bar.volumeScrolled(r.n * 0.05)
                }
            }
            TapHandler { onTapped: bar.muteClicked() }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }

        Item {  // network: three rising bars, dim with a rust x when offline
            anchors.verticalCenter: parent.verticalCenter
            width: 6 * bar.k; height: 7 * bar.k
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    x: index * 2 * bar.k
                    y: (7 - (index * 2 + 3)) * bar.k
                    width: bar.k
                    height: (index * 2 + 3) * bar.k
                    color: bar.online ? "#ebcfb1" : "#4b525c"
                }
            }
            Rectangle {
                visible: !bar.online
                x: 5 * bar.k; y: 0; width: bar.k; height: 3 * bar.k; color: "#c7582e"
            }
            Rectangle {
                visible: !bar.online
                x: 5 * bar.k; y: 4 * bar.k; width: bar.k; height: bar.k; color: "#c7582e"
            }
            TapHandler { onTapped: bar.settingsClicked() }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }

        Row {   // battery: four pixel cells, ochre to rust as it drains, a bolt when charging
            visible: bar.battery >= 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2 * bar.k
            Image {
                visible: bar.charging
                anchors.verticalCenter: parent.verticalCenter
                source: "file://" + bar.dir + "/bolt.png"
                smooth: false
                width: 3 * bar.k; height: 6 * bar.k
            }
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: 13 * bar.k; height: 7 * bar.k
                readonly property int cells: Math.max(bar.battery > 0 ? 1 : 0, Math.ceil(bar.battery / 25))
                readonly property color fill: bar.battery < 20 ? "#c7582e" : bar.battery < 50 ? "#bd8e59" : "#dcb57e"
                Rectangle { x: 0; y: 0; width: 12 * bar.k; height: 7 * bar.k; color: "#87776d" }
                Rectangle { x: bar.k; y: bar.k; width: 10 * bar.k; height: 5 * bar.k; color: "#131217" }
                Rectangle { x: 12 * bar.k; y: 2 * bar.k; width: bar.k; height: 3 * bar.k; color: "#87776d" }
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        visible: index < parent.cells
                        x: (2 + index * 2) * bar.k
                        y: 2 * bar.k
                        width: bar.k
                        height: 3 * bar.k
                        color: parent.fill
                    }
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(bar.battery) + "%"
                color: bar.battery < 20 && !bar.charging ? "#c7582e" : "#ab9a8c"
                font.family: bar.fontFamily; font.pixelSize: Math.round(11 * bar.fontScale)
                renderType: Text.NativeRendering
            }
            TapHandler { onTapped: bar.settingsClicked() }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }
    }
}
