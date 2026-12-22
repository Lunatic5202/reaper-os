// Reaper OS lock screen: LockView on every screen, behind the Wayland
// session lock, with your password checked by PAM (/etc/pam.d/reaper-lock).
// With a fingerprint reader set up (fprintd-enroll), a touch unlocks it too:
// a second PAM check (/etc/pam.d/reaper-lock-finger) listens alongside the
// password box the whole time the screen is locked.
// reaper-lock asks for it over IPC (`qs ipc call lock lock`) and falls back
// to hyprlock if this lock can't take the screens within a few seconds.
//
// Never stuck at the password, the usual trouble after sleep on other rices:
// a check that hangs gives up after twenty seconds so you can type again, a
// wrong password says when Caps Lock is on or another keyboard layout is in
// use, and if the shell itself falls over while locked, reaper-desktop starts
// it again and it locks at once (a marker in $XDG_RUNTIME_DIR/reaper-os).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.Mpris

Scope {
    id: root
    property bool locked: false
    property string auth: "idle"        // idle | checking | failed | accepted
    property string notice: ""
    property string pending: ""
    // The scene that plays as it opens: never the same one twice running.
    readonly property var cutins: ["slash", "stage", "banner", "fight", "battle"]
    property string cutin: ""
    function pickCutin() {
        const rest = cutins.filter(c => c !== cutin)
        cutin = rest[Math.floor(Math.random() * rest.length)]
    }

    // Notifications that come in while it's locked, counted by app for the
    // lock screen (LockView). Names only, in the lock font's letters.
    property real lockedAt: 0
    function plain(app) {
        const s = String(app || "").toUpperCase().replace(/[^A-Z0-9 .,:'?!/-]/g, " ").replace(/\s+/g, " ").trim()
        return s.length ? (s.length > 18 ? s.slice(0, 17).trim() + "." : s) : "AN APP"
    }
    // What's playing, for the line above the entry: the one playing, else the first.
    readonly property var player: {
        const list = Mpris.players ? Mpris.players.values : []
        for (const p of list) if (p && p.isPlaying) return p
        return list.length > 0 ? list[0] : null
    }
    readonly property var waiting: {
        if (!locked) return []
        const by = {}, order = []
        for (const n of History.items) {
            if (!n.at || n.at.getTime() < lockedAt) continue
            const a = plain(n.app)
            if (!(a in by)) { by[a] = { app: a, count: 0, urgent: false }; order.push(a) }
            by[a].count += 1
            if (n.urgency >= 2) by[a].urgent = true
        }
        return order.map(a => by[a])
    }

    // Started again by reaper-desktop after falling over while locked: lock at once.
    Component.onCompleted: if (Quickshell.env("REAPER_RELOCK") === "1") root.locked = true
    readonly property string marker: 'd="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/reaper-os"; '
    onLockedChanged: {
        Quickshell.execDetached(["sh", "-c", locked ? marker + 'mkdir -p "$d" && : > "$d/locked"' : marker + 'rm -f "$d/locked"'])
        if (locked) lockedAt = Date.now()
        Reaper.locked = locked
        if (locked) { auth = "idle"; notice = ""; fingerCheck.running = true }
        else if (finger.active) finger.abort()
        // With a cut-in, its own sound stands in for the unlock chime.
        if (locked) Sound.play("lock")
        else if (Motion.reduced) Sound.play("unlock")
    }

    onAuthChanged: if (auth === "failed") Sound.play("wrong")
    function check(password) {
        if (auth !== "idle") return
        pending = password
        notice = ""
        auth = "checking"
        stuck.restart()
        pam.start()
    }
    // A check that never answers (a PAM module waiting on a device that
    // went away in sleep) lets go, so the box takes a password again.
    Timer {
        id: stuck
        interval: 20000
        onTriggered: if (root.auth === "checking") {
            pam.abort()
            root.pending = ""
            root.notice = "that took too long. try again"
            root.auth = "idle"
        }
    }
    // After a wrong password: is Caps Lock on, or another layout in use?
    Process {
        id: keysCheck
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector { id: keysOut; onStreamFinished: root.notice = root.notice || root.keyHint(keysOut.text) }
    }
    function keyHint(json) {
        try {
            const kbs = (JSON.parse(json).keyboards || [])
            const kb = kbs.find(k => k.main) || kbs[0]
            if (!kb) return ""
            if (kb.capsLock) return "caps lock is on"
            if (String(kb.layout || "").indexOf(",") > 0 && kb.active_keymap)
                return "keyboard: " + String(kb.active_keymap).toLowerCase()
        } catch (e) {}
        return ""
    }

    PamContext {
        id: pam
        config: "reaper-lock"
        onPamMessage: {
            if (pam.responseRequired) {
                pam.respond(root.pending)
                root.pending = ""
            } else if (pam.message) {
                // Like a lockout after too many tries; the box shows it.
                root.notice = pam.message
            }
        }
        onCompleted: result => {
            stuck.stop()
            root.pending = ""
            if (result === PamResult.Success) {
                root.accept()
            } else {
                root.auth = "failed"
                keysCheck.running = true
                settle.restart()
            }
        }
    }
    function accept() {
        if (root.auth === "accepted") return
        if (finger.active) finger.abort()
        root.pickCutin()
        if (!Motion.reduced) Sound.scene(root.cutin)
        root.auth = "accepted"
        release.restart()
    }

    // -- Fingerprint: only when fprintd is there and has a finger enrolled.
    property bool hasFinger: false
    Process {
        id: fingerCheck
        command: ["sh", "-c", 'command -v fprintd-list >/dev/null && fprintd-list "$USER" 2>/dev/null | grep -q "^ *#"']
        onExited: code => {
            root.hasFinger = code === 0
            if (root.hasFinger && root.locked && !finger.active) finger.start()
        }
    }
    PamContext {
        id: finger
        config: "reaper-lock-finger"
        onPamMessage: {
            if (finger.responseRequired) finger.respond("")
            else if (finger.messageIsError && finger.message) root.notice = finger.message
        }
        onCompleted: result => {
            if (result === PamResult.Success && root.locked) root.accept()
            // A miss, or the reader timed out: listen again while still locked.
            else if (root.locked) fingerAgain.restart()
        }
    }
    Timer { id: fingerAgain; interval: 1500; onTriggered: if (root.locked && root.auth !== "accepted" && !finger.active) finger.start() }
    Timer { id: settle; interval: 1600; onTriggered: if (root.auth === "failed") root.auth = "idle" }
    // He wakes, the clock and box dither away and the cut-in plays, then the
    // desktop returns. A key or a click skips straight to it. The timer only
    // lets go if the cut-in never reports its end; with reduced motion there
    // is no cut-in and it lets go at once.
    Timer {
        id: release
        interval: Motion.ms(4000)
        onTriggered: root.letGo()
    }
    function letGo() {
        release.stop()
        root.locked = false
        root.auth = "idle"
    }

    WlSessionLock {
        id: session
        locked: root.locked

        WlSessionLockSurface {
            color: "#131217"
            LockView {
                anchors.fill: parent
                nightMeta: SceneFiles.night
                dayMeta: SceneFiles.day
                duskMeta: SceneFiles.dusk
                dawnMeta: SceneFiles.dawn
                sprites: SceneFiles.sprites
                candles: Bond.candles
                flowers: Bond.flowers
                keepsakeSeed: Bond.seed
                snow: Weather.shown ? Weather.sky === "snow" : Reaper.winter
                season: Reaper.season
                clock12: Look.clock12
                weather: Weather.sky
                weatherAmount: Weather.amount
                flashes: !Motion.reduced
                phase: Mode.phase
                auth: root.auth
                notice: root.notice
                reduced: Motion.reduced
                cutin: root.cutin
                waiting: root.waiting
                touch: Osk.can
                battery: BatterySaver.laptop ? BatterySaver.level : -1
                charging: BatterySaver.laptop && !BatterySaver.draining
                media: root.player ? { title: root.player.trackTitle || "", artist: root.player.trackArtist || "",
                                       playing: root.player.isPlaying, canPrev: root.player.canGoPrevious,
                                       canNext: root.player.canGoNext } : null
                onMediaPrevious: if (root.player && root.player.canGoPrevious) root.player.previous()
                onMediaToggle: if (root.player) root.player.togglePlaying()
                onMediaNext: if (root.player && root.player.canGoNext) root.player.next()
                onSubmitted: password => root.check(password)
                onSkipped: if (root.auth === "accepted") { Sound.stopScene(); root.letGo() }
                onCutinDone: if (root.auth === "accepted") root.letGo()
            }
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { root.locked = true }
        function secure(): bool { return session.secure }
        // Let go of a lock that never took the screens, so hyprlock can.
        function abandon(): void { if (!session.secure) root.locked = false }
    }
}
