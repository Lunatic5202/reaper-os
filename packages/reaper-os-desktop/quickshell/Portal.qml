// Hotel, airport and café Wi-Fi that shows a sign-in page first. When
// NetworkManager finds its connectivity check caught by such a page
// ("portal"), a notification offers to open it, and the launcher has
// "Sign in to this Wi-Fi" until you're through. The page is reached by
// opening NetworkManager's own check address in your browser, which the
// network sends to its sign-in page; while it's open the shell asks
// NetworkManager to look again every few seconds and says once when you're
// online. Nothing is filled in or sent for you.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: portal
    // "full", "portal", "limited", "none" or "unknown", as nmcli says it.
    property string state: "unknown"
    readonly property bool caught: state === "portal"
    // Offered once each time a network starts asking.
    property bool offered: false
    // Looking again after the page was opened, for a few minutes at most.
    property int tries: 0
    property string address: "http://ping.archlinux.org/nm-check.txt"
    // Any line from NetworkManager: something about the network changed
    // (Vpn.qml reads its list again).
    signal changed()

    // The state from `nmcli networking connectivity`, or a line of
    // `nmcli monitor` ("Connectivity is now 'portal'"); "" when it says nothing.
    function read(line) {
        const t = String(line).trim()
        let m = t.match(/^Connectivity is now '(full|portal|limited|none|unknown)'$/)
        if (m) return m[1]
        m = t.match(/^(full|portal|limited|none|unknown)$/)
        return m ? m[1] : ""
    }
    // The check address from NetworkManager's config ("uri=..."), plain http
    // only: a sign-in page can only step in on a page that isn't encrypted.
    function uri(text) {
        for (const line of String(text).split("\n")) {
            const m = line.trim().match(/^uri=(http:\/\/[A-Za-z0-9.-]+(:[0-9]{1,5})?(\/[A-Za-z0-9._~\/-]*)?)$/)
            if (m) return m[1]
        }
        return ""
    }
    function seen(s) {
        if (!s) return
        const was = state
        state = s
        if (s === "portal" && !offered) { offered = true; offer() }
        if (s !== "portal") {
            offered = false
            if (was === "portal" && tries > 0 && s === "full")
                Quickshell.execDetached(["notify-send", "-a", "Reaper OS", "-i", "network-wireless", "You're online", "The Wi-Fi let you through."])
            tries = 0
        }
    }
    function offer() {
        if (ask.running) return
        ask.command = ["notify-send", "-a", "Reaper OS", "-i", "network-wireless", "-t", "120000", "-A", "open=Sign in",
                       "This Wi-Fi wants you to sign in", "Hotel and airport networks show a page first. Sign in opens it in your browser."]
        ask.running = true
    }
    function open() {
        Quickshell.execDetached(["xdg-open", address])
        tries = 36          // every 5 s for 3 minutes
    }

    Process {
        command: ["sh", "-c", "NetworkManager --print-config 2>/dev/null | sed -n '/^\\[connectivity\\]/,/^\\[/p'"]
        running: true
        stdout: StdioCollector { onStreamFinished: { const u = portal.uri(text); if (u) portal.address = u } }
    }
    Process {
        id: first
        command: ["env", "LC_ALL=C", "nmcli", "networking", "connectivity"]
        running: true
        stdout: StdioCollector { onStreamFinished: portal.seen(portal.read(text)) }
    }
    // NetworkManager says when connectivity changes (in English, to be read);
    // started again if nmcli stops.
    Process {
        id: monitor
        command: ["env", "LC_ALL=C", "nmcli", "monitor"]
        running: true
        stdout: SplitParser { onRead: line => { portal.changed(); portal.seen(portal.read(line)) } }
        onExited: again.start()
    }
    Timer { id: again; interval: 30000; onTriggered: monitor.running = true }
    Process {
        id: ask
        stdout: StdioCollector { id: answer }
        onExited: if (answer.text.trim() === "open") portal.open()
    }
    Process {
        id: check
        command: ["env", "LC_ALL=C", "nmcli", "networking", "connectivity", "check"]
        stdout: StdioCollector { onStreamFinished: portal.seen(portal.read(text)) }
    }
    Timer {
        interval: 5000; repeat: true
        running: portal.tries > 0
        onTriggered: { portal.tries--; if (!check.running) check.running = true }
    }
}
