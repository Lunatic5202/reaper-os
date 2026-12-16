// The pure part of Hotspot.qml (sharing your internet over Wi-Fi), run in node:
// node tests/test-hotspot.js packages/reaper-os-desktop/quickshell/Hotspot.qml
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
let h = parse("hotspot\ton\tReaper-box\tash and ember\n")
want(h.can && h.on && h.name === "Reaper-box" && h.password === "ash and ember", "on, with its name and password: " + JSON.stringify(h))
h = parse("hotspot\toff\t\t\n")
want(h.can && !h.on && h.name === "", "made never, but it can be: " + JSON.stringify(h))
h = parse("hotspot\tnone\n")
want(!h.can && !h.on, "no Wi-Fi adapter, no hotspot")
h = parse("fail\tno\n\n")
want(!h.can && !h.on, "an odd answer is no hotspot")
if (bad) process.exit(1)
console.log("hotspot: all good")
