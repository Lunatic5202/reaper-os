// Quick settings: Super+A (Hyprland's global shortcut reaper:settings), a tap
// on the bar's right side, or `qs ipc call settings toggle` opens QuickPanel
// under the bar on the focused screen. Esc or a click outside closes it.
//
// Wi-Fi comes from NetworkManager (nmcli), Bluetooth from BlueZ
// (bluetoothctl), brightness from brightnessctl, sound from PipeWire and the
// music from any MPRIS player. None of it is read while the panel is closed;
// while it's open, Wi-Fi and Bluetooth are read every 3 seconds and the
// music's position once a second. The media keys work whether it's open or not.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Quickshell.Services.UPower

Scope {
    id: root
    property bool open: false
    function toggle() { open = !open }
    // A right click on Wi-Fi or Bluetooth asks for the Settings window.
    signal moreRequested(string page)
    property real battery: -1
    property bool charging: false

    property real reveal: open ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Motion.ms(root.open ? 170 : 120); easing.type: root.open ? Easing.OutCubic : Easing.InCubic } }

    GlobalShortcut {
        appid: "reaper"
        name: "settings"
        description: "Open Reaper OS quick settings"
        onPressed: root.toggle()
    }
    GlobalShortcut { appid: "reaper"; name: "playpause"; description: "Play or pause the music"; onPressed: if (root.player && root.player.canTogglePlaying) root.player.togglePlaying() }
    GlobalShortcut { appid: "reaper"; name: "next"; description: "Next track"; onPressed: if (root.player && root.player.canGoNext) root.player.next() }
    GlobalShortcut { appid: "reaper"; name: "previous"; description: "Previous track"; onPressed: if (root.player && root.player.canGoPrevious) root.player.previous() }
    IpcHandler {
        target: "settings"
        function toggle(): void { root.toggle() }
    }

    // -- Wi-Fi --
    property bool wifiPresent: false
    property bool wifiOn: false
    property string wifiName: ""
    Process {
        id: wifiRead
        // The radio says "enabled" even with no Wi-Fi card, so ask for a card too.
        command: ["sh", "-c", "nmcli -t -f WIFI general 2>/dev/null; nmcli -t -f ACTIVE,SSID device wifi list --rescan no 2>/dev/null | sed -n 's/^yes://p' | head -n1; echo; nmcli -t -f TYPE device 2>/dev/null | grep -cx wifi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n")
                root.wifiPresent = parseInt(lines[lines.length - 2] || lines[lines.length - 1] || "0") > 0
                root.wifiOn = root.wifiPresent && lines[0].trim() === "enabled"
                root.wifiName = (lines[1] || "").trim().replace(/\\:/g, ":")
            }
        }
    }
    function setWifi(on) {
        wifiOn = on
        Quickshell.execDetached(["nmcli", "radio", "wifi", on ? "on" : "off"])
        settle.restart()
    }

    // -- Bluetooth --
    property bool btPresent: false
    property bool btOn: false
    property string btName: ""
    Process {
        id: btRead
        command: ["sh", "-c", "bluetoothctl show 2>/dev/null | sed -n 's/^[[:space:]]*Powered: //p' | head -n1; bluetoothctl devices Connected 2>/dev/null | sed -n 's/^Device [0-9A-F:]* //p' | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n")
                const p = lines[0].trim()
                root.btPresent = p.length > 0
                root.btOn = p === "yes"
                root.btName = (lines[1] || "").trim()
            }
        }
    }
    function setBluetooth(on) {
        btOn = on
        Quickshell.execDetached(["bluetoothctl", "power", on ? "on" : "off"])
        settle.restart()
    }
    // Radios take a moment to change; read again soon after a switch.
    Timer { id: settle; interval: 900; onTriggered: root.refresh() }

    // -- brightness --
    property real brightness: -1
    Process {
        id: lightRead
        command: ["brightnessctl", "-m", "-c", "backlight"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",")
                const pct = f.length >= 4 ? parseInt(f[3]) : NaN
                root.brightness = isNaN(pct) ? -1 : pct / 100
            }
        }
    }
    function setBrightness(v) {
        brightness = v
        lightWrite.command = ["brightnessctl", "-q", "-c", "backlight", "set", Math.round(v * 100) + "%"]
        lightWrite.running = true
    }
    Process { id: lightWrite }

    function refresh() {
        if (!wifiRead.running) wifiRead.running = true
        if (!btRead.running) btRead.running = true
        if (!lightRead.running) lightRead.running = true
    }
    onOpenChanged: if (open) { refresh(); ScreenTurn.look(); Osk.look(); if (feed.path.length > 0) feed.reload() }
    Timer {
        interval: 3000
        repeat: true
        running: root.open
        onTriggered: { if (!wifiRead.running) wifiRead.running = true; if (!btRead.running) btRead.running = true }
    }

    // -- battery, from reaperd's feed (the bar reads the same file) --
    FileView {
        id: feed
        path: Quickshell.env("DEATHREAPER_SYSTEM_FILE") || ""
        printErrors: false
        blockLoading: false
        onLoaded: {
            let v = null
            try { v = JSON.parse(text()) } catch (_) {}
            if (!v || v.version !== 1) return
            root.battery = typeof v.battery === "number" ? v.battery : -1
            root.charging = v.charging === true
        }
    }

    // -- sound --
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [root.sink, root.source].filter(n => n) }
    // Power mode, from power-profiles-daemon: saving, balanced, full fire.
    readonly property string power: PowerProfiles.profile === PowerProfile.PowerSaver ? "saver"
        : PowerProfiles.profile === PowerProfile.Performance ? "performance" : "balanced"
    function cyclePower() {
        const p = PowerProfiles.profile
        PowerProfiles.profile = p === PowerProfile.PowerSaver ? PowerProfile.Balanced
            : p === PowerProfile.Balanced && PowerProfiles.hasPerformanceProfile ? PowerProfile.Performance
            : PowerProfile.PowerSaver
    }

    // -- music: the one playing, else the first one there --
    readonly property var player: {
        const list = Mpris.players ? Mpris.players.values : []
        for (const p of list) if (p && p.isPlaying) return p
        return list.length > 0 ? list[0] : null
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.open && root.player !== null && root.player.isPlaying
        onTriggered: root.player.positionChanged()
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
            color: "transparent"
            exclusionMode: ExclusionMode.Normal
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "reaper-settings"
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: clickArea }
            Item { id: clickArea; width: root.open ? win.width : 0; height: root.open ? win.height : 0 }

            TapHandler { onTapped: root.open = false }

            QuickPanel {
                fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                titleFamily: Look.titleFamily; titleScale: Look.titleScale
                id: panel
                x: win.width - width - 12
                y: 8
                barDir: "/usr/share/reaper-os/bar"
                reveal: root.reveal
                animate: !Motion.reduced
                Component.onCompleted: forceActiveFocus()

                wifiPresent: root.wifiPresent
                wifiOn: root.wifiOn
                wifiName: root.wifiName
                btPresent: root.btPresent
                btOn: root.btOn
                btName: root.btName
                btBattery: Gear.level(root.btName)
                modeSetting: Mode.setting
                day: Mode.day
                quiet: Quiet.shown
                held: Quiet.held
                quietUntil: Quiet.endsAt > 0 ? Qt.formatDateTime(new Date(Quiet.endsAt), Look.timeFormat) : ""
                sounds: Sound.ui
                ambience: Sound.ambience
                nightLight: NightLight.setting
                nightLightActive: NightLight.active
                awake: Awake.on
                volume: root.sink && root.sink.audio ? root.sink.audio.volume : 0
                muted: root.sink && root.sink.audio ? root.sink.audio.muted : false
                brightness: root.brightness
                battery: root.battery
                charging: root.charging
                hasPlayer: root.player !== null
                title: root.player ? root.player.trackTitle : ""
                artist: root.player ? root.player.trackArtist : ""
                playing: root.player ? root.player.isPlaying : false
                progress: root.player && root.player.positionSupported && root.player.length > 0 ? root.player.position / root.player.length : -1
                canPrev: root.player ? root.player.canGoPrevious : false
                canNext: root.player ? root.player.canGoNext : false

                onWifiToggled: if (root.wifiPresent) root.setWifi(!root.wifiOn)
                onWifiMore: { root.open = false; root.moreRequested("wifi") }
                onBtToggled: if (root.btPresent) root.setBluetooth(!root.btOn)
                onBtMore: { root.open = false; root.moreRequested("bluetooth") }
                onSoundMore: { root.open = false; root.moreRequested("sound") }
                onModeClicked: Mode.cycle()
                onQuietToggled: Quiet.toggle()
                onSoundsToggled: { Sound.set(!Sound.ui, Sound.ambience); if (Sound.ui) Sound.play("open") }
                onAmbienceToggled: Sound.set(Sound.ui, !Sound.ambience)
                onNightLightClicked: NightLight.cycle()
                onAwakeToggled: Awake.toggle()
                power: root.power
                onPowerClicked: root.cyclePower()
                hasMic: !!(root.source && root.source.audio)
                micMuted: root.source && root.source.audio ? root.source.audio.muted : false
                onMicToggled: if (root.source && root.source.audio) root.source.audio.muted = !root.source.audio.muted
                vpns: Vpn.list.map(v => v.name)
                vpnOn: Vpn.on
                onVpnToggled: Vpn.quick()
                onVpnMore: { root.open = false; root.moreRequested("wifi") }
                hotspotCan: Hotspot.can
                hotspotOn: Hotspot.on
                hotspotName: Hotspot.name
                onHotspotToggled: Hotspot.toggle()
                airplaneCan: Airplane.can
                airplaneOn: Airplane.on
                onAirplaneToggled: Airplane.toggle()
                rotateCan: ScreenTurn.can
                rotateLocked: ScreenTurn.locked
                onRotateToggled: ScreenTurn.toggle()
                oskCan: Osk.can
                oskOn: Osk.open
                onOskToggled: { Osk.toggle(); root.open = false }
                onVolumeSet: v => { if (root.sink && root.sink.audio) { root.sink.audio.muted = false; root.sink.audio.volume = v } }
                onMuteToggled: if (root.sink && root.sink.audio) root.sink.audio.muted = !root.sink.audio.muted
                onBrightnessSet: v => root.setBrightness(v)
                onPrevious: root.player.previous()
                onPlayPause: root.player.togglePlaying()
                onNext: root.player.next()
                onCloseRequested: root.open = false
            }
        }
    }
}
