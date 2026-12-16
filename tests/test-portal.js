// The pure parts of Portal.qml (Wi-Fi that wants you to sign in), run in node:
// node tests/test-portal.js packages/reaper-os-desktop/quickshell/Portal.qml
const fs = require("fs")
const src = fs.readFileSync(process.argv[2], "utf8")
function grab(name) {
    const at = src.indexOf("function " + name + "(")
    if (at < 0) throw new Error("no " + name)
    let i = src.indexOf("{", at), depth = 0
    for (; i < src.length; i++) {
        if (src[i] === "{") depth++
        else if (src[i] === "}" && --depth === 0) break
    }
    return src.slice(at, i + 1)
}
const { read, uri } = new Function(["read", "uri"].map(grab).join("\n") + "\nreturn { read, uri }")()
let bad = 0
const want = (ok, what) => { if (!ok) { bad++; console.log("FAIL " + what) } }
want(read("Connectivity is now 'portal'") === "portal", "nmcli monitor's line")
want(read("Connectivity is now 'full'\n") === "full", "online again")
want(read("portal\n") === "portal" && read("limited") === "limited", "nmcli networking connectivity")
want(read("wlan0: connected") === "" && read("") === "" && read("Connectivity is now 'weird'") === "", "anything else says nothing")
want(uri("[connectivity]\nenabled=true\nuri=http://ping.archlinux.org/nm-check.txt\nresponse=NetworkManager is online\n") === "http://ping.archlinux.org/nm-check.txt", "Arch's check address")
want(uri("[connectivity]\nuri=https://example.org/check\n") === "", "an https address can't show a sign-in page, so it's not used")
want(uri("[connectivity]\nuri=http://a.b/x?y=$(rm)\n") === "" && uri("") === "", "odd addresses aren't used")
want(uri("uri=http://nmcheck.gnome.org/check_network_status.txt") === "http://nmcheck.gnome.org/check_network_status.txt", "GNOME's")
// What happens as the state changes, with the notifications counted.
const body = grab("seen").replace(/^function seen\(s\) \{/, "").replace(/\}$/, "")
const p = { state: "unknown", offered: false, tries: 0, offers: 0, online: 0 }
const seen = new Function("portal", "Quickshell", "s", "with (portal) {" + body + "}")
const Q = { execDetached: () => p.online++ }
p.offer = () => p.offers++
const step = s => seen(p, Q, s)
step("portal"); step("portal")
want(p.offers === 1, "offered once while it keeps saying portal")
p.tries = 10; step("full")
want(p.online === 1 && p.tries === 0 && !p.offered, "says once you're through after the page was opened")
step("portal")
want(p.offers === 2, "a new portal (another network) is offered again")
step("none"); step("full")
want(p.online === 1, "no 'you're online' when the page was never opened")
if (bad) process.exit(1)
console.log("portal: all good")
