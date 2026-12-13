// Reaper OS lock screen: LockView on every screen, behind the Wayland
// session lock, with your password checked by PAM (/etc/pam.d/reaper-lock).
// With a fingerprint reader set up (fprintd-enroll), a touch unlocks it too:
// a second PAM check (/etc/pam.d/reaper-lock-finger) listens alongside the
// password box the whole time the screen is locked.
// reaper-lock asks for it over IPC (`qs ipc call lock lock`) and falls back
// to hyprlock if this lock can't take the screens within a few seconds.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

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

    onLockedChanged: {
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
        pam.start()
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
            root.pending = ""
            if (result === PamResult.Success) {
                root.accept()
            } else {
                root.auth = "failed"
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
        id: lock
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
                weather: Weather.sky
                weatherAmount: Weather.amount
                flashes: !Motion.reduced
                phase: Mode.phase
                auth: root.auth
                notice: root.notice
                reduced: Motion.reduced
                cutin: root.cutin
                onSubmitted: password => root.check(password)
                onSkipped: if (root.auth === "accepted") { Sound.stopScene(); root.letGo() }
                onCutinDone: if (root.auth === "accepted") root.letGo()
            }
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { root.locked = true }
        function secure(): bool { return lock.secure }
        // Let go of a lock that never took the screens, so hyprlock can.
        function abandon(): void { if (!lock.secure) root.locked = false }
    }
}
