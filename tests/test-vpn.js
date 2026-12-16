// The pure part of Vpn.qml (your VPNs in the bar and the launcher), run in node:
// node tests/test-vpn.js packages/reaper-os-desktop/quickshell/Vpn.qml
const fs = require("fs")
const src = fs.readFileSync(process.argv[2], "utf8")
const at = src.indexOf("function parse(")
let i = src.indexOf("{", at), depth = 0
for (; i < src.length; i++) {
    if (src[i] === "{") depth++
    else if (src[i] === "}" && --depth === 0) break
}
const parse = new Function(src.slice(at, i + 1) + "\nreturn parse")()
let bad = 0
const want = (ok, what) => { if (!ok) { bad++; console.log("FAIL " + what) } }
const l = parse("vpn\t1\twireguard\tOffice\nvpn\t0\tvpn\tHome\tVPN\nvpnfile\twireguard\t/x.conf\nfail\tno\n\n")
want(l.length === 2, "only vpn lines: " + JSON.stringify(l))
want(l[0].name === "Office" && l[0].active && l[0].kind === "wireguard", "a WireGuard VPN that's on")
want(l[1].name === "Home\tVPN" && !l[1].active, "a name with a tab stays whole")
want(parse("").length === 0 && parse("vpn\t1\n").length === 0, "nothing, or a short line, is no VPN")
if (bad) process.exit(1)
console.log("vpn: all good")
