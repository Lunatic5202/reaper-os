// Reaper OS sign-in: the lock screen's graveyard (LockView.qml) as greetd's
// greeter, on an installed Reaper OS. reaper-greeter runs it in cage, a
// one-window Wayland compositor, as greetd's own "greeter" user:
//
//     qs -p /usr/share/reaper-os/quickshell/greeter.qml
//
// Whose account: the people on this computer (uid 1000 and up with a shell
// they can sign in with), the last one to sign in first; Up and Down step
// through them when there's more than one. The password goes to greetd,
// which asks PAM, and once it's right the unlock cut-in plays and greetd
// starts reaper-session. Anything PAM asks besides the password (a second
// factor, an expired password) is said in words, and tuigreet, which
// reaper-greeter falls back to, can answer it.
//
// For the install test, `qs -p .../greeter.qml ipc call greeter login PASSWORD`
// signs in the shown account as if it were typed, and `state` says how it went.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd

ShellRoot {
    id: root
    readonly property string share: "/usr/share/reaper-os"
    readonly property string lastFile: "/var/lib/reaper-greeter/last-user"
    property var users: []                  // account names
    property int userIndex: 0
    readonly property string user: users.length ? users[Math.max(0, Math.min(userIndex, users.length - 1))] : ""
    property string auth: "idle"            // idle | checking | failed | accepted
    property string notice: ""
    property string pending: ""
    property bool answered: false           // the password went to PAM once
    property int turnedAway: 0              // wrong passwords so far, for the install test
    property string lastError: ""
    property real failedAt: 0
    property int turnedAwayAt: 0
    onTurnedAwayChanged: { failedAt = Date.now(); turnedAwayAt = turnedAway }
    Timer { id: errorSoon; interval: 400; onTriggered: root.notice = "the sign-in service had an error" }
    property bool touch: false
    readonly property var cutins: ["slash", "stage", "banner", "fight", "battle"]
    property string cutin: cutins[Math.floor(Math.random() * cutins.length)]

    // -- who can sign in --
    Process {
        running: true
        command: ["sh", "-c", 'getent passwd | awk -F: \'$3 >= 1000 && $3 < 60000 && $7 !~ /(nologin|false)$/ { print $1 }\'; echo @@; cat "$1" 2>/dev/null', "sh", root.lastFile]
        stdout: StdioCollector {
            onStreamFinished: {
                const at = text.indexOf("@@")
                const names = text.slice(0, at < 0 ? text.length : at).split("\n").map(s => s.trim()).filter(s => s.length)
                const last = at < 0 ? "" : text.slice(at + 2).trim()
                root.users = names
                const i = names.indexOf(last)
                root.userIndex = i >= 0 ? i : 0
            }
        }
    }
    // A touchscreen: a tap brings keys on the screen to type with.
    Process {
        running: true
        command: ["sh", "-c", 'for d in /sys/class/input/event*; do udevadm info -q property "$d" 2>/dev/null | grep -qx ID_INPUT_TOUCHSCREEN=1 && { echo yes; exit; }; done']
        stdout: StdioCollector { onStreamFinished: root.touch = text.trim() === "yes" }
    }

    function step(d) {
        if (users.length < 2 || auth === "checking") return
        userIndex = (userIndex + d + users.length) % users.length
        notice = ""
    }
    function submit(password) {
        if (!user.length || auth === "checking" || auth === "accepted") return
        notice = ""
        if (!Greetd.available) { auth = "failed"; notice = "greetd isn't answering"; return }
        pending = password
        lastError = ""
        answered = false
        auth = "checking"
        Greetd.createSession(user)
    }
    // greetd starts the session once the cut-in has played (or straight
    // away, if it can't).
    function finish() {
        if (auth !== "accepted") return
        // Not before who signed in is written down.
        if (launching.running) { notYet.restart(); return }
        Greetd.launch(["reaper-session"], [], true)
    }
    Timer { id: notYet; interval: 100; onTriggered: root.finish() }
    Timer { id: fallback; interval: 4000; onTriggered: root.finish() }
    // As soon as the password is right, while the cut-in plays: who signed
    // in, for next time, and a mark that tells reaper-greeter this quit for
    // a session, not a fault.
    Process {
        id: launching
        command: ["sh", "-c", 'printf "%s\\n" "$1" > "$2" 2>/dev/null; : > "${XDG_RUNTIME_DIR:-/tmp}/reaper-greeter-launched"', "sh", root.user, root.lastFile]
    }

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired && !echoResponse && !root.answered) {
                root.answered = true
                Greetd.respond(root.pending)
                root.pending = ""
            } else if (responseRequired) {
                // Something besides the password: say what, and start over.
                root.notice = String(message).toLowerCase().replace(/[^a-z0-9 .,:'?!/-]/g, "").slice(0, 40)
                Greetd.cancelSession()
                root.auth = "failed"
            } else if (error) {
                root.notice = String(message).toLowerCase().replace(/[^a-z0-9 .,:'?!/-]/g, "").slice(0, 40)
            }
        }
        function onAuthFailure(message) {
            root.pending = ""
            root.turnedAway += 1
            root.auth = "failed"
            // The error that comes with a wrong password isn't news.
            errorSoon.stop()
            root.notice = ""
        }
        // greetd also reports a wrong password as an error, before or after
        // authFailure: it's said only if no authFailure comes with it.
        function onError(error) {
            root.pending = ""
            root.lastError = String(error)
            if (root.auth === "checking") root.auth = "failed"
            if (root.turnedAwayAt !== root.turnedAway || Date.now() - root.failedAt > 1000) errorSoon.restart()
        }
        function onReadyToLaunch() {
            root.pending = ""
            root.auth = "accepted"
            launching.running = true
            fallback.restart()
        }
    }
    // After a wrong password the box is free again once the reaper has frowned.
    Timer { interval: 1500; running: root.auth === "failed"; onTriggered: root.auth = "idle" }

    IpcHandler {
        target: "greeter"
        function login(password: string): void { root.submit(password) }
        function state(): string {
            return root.auth + " as " + root.user + ", " + root.users.length + " to pick from, turned away " + root.turnedAway
                + (root.notice ? ", saying " + root.notice : "") + (root.lastError ? ", greetd said " + root.lastError : "")
        }
    }

    FloatingWindow {
        visible: true
        color: "#0b0a0d"
        title: "Reaper OS sign in"
        LockView {
            id: view
            anchors.fill: parent
            share: root.share
            nightMeta: SceneFiles.night
            dayMeta: SceneFiles.day
            duskMeta: SceneFiles.dusk
            dawnMeta: SceneFiles.dawn
            sprites: SceneFiles.sprites
            phase: {
                const h = new Date().getHours()
                return h >= 5 && h < 8 ? "dawn" : h >= 8 && h < 17 ? "day" : h >= 17 && h < 20 ? "dusk" : "night"
            }
            auth: root.auth
            notice: root.notice
            cutin: root.cutin
            touch: root.touch
            who: root.user
            whoSteps: root.users.length > 1
            onWhoStep: d => root.step(d)
            onSubmitted: password => root.submit(password)
            onCutinDone: root.finish()
            onSkipped: root.finish()
        }
    }
}
