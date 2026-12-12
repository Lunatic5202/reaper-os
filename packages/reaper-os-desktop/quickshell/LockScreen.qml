// Reaper OS lock screen: LockView on every screen, behind the Wayland
// session lock, with your password checked by PAM (/etc/pam.d/reaper-lock).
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

    onLockedChanged: {
        Reaper.locked = locked
        if (locked) { auth = "idle"; notice = "" }
        Sound.play(locked ? "lock" : "unlock")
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
                root.auth = "accepted"
                release.restart()
            } else {
                root.auth = "failed"
                settle.restart()
            }
        }
    }
    Timer { id: settle; interval: 1600; onTriggered: if (root.auth === "failed") root.auth = "idle" }
    // He wakes and the clock and box dither away, then the desktop returns.
    Timer {
        id: release
        interval: Motion.ms(900)
        onTriggered: {
            root.locked = false
            root.auth = "idle"
        }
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
                phase: Mode.phase
                auth: root.auth
                notice: root.notice
                reduced: Motion.reduced
                onSubmitted: password => root.check(password)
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
