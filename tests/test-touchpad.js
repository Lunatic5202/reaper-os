// The pure part of Touchpad.qml (the touchpad off while a mouse works), run in node:
// node tests/test-touchpad.js packages/reaper-os-desktop/quickshell/Touchpad.qml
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
let a = parse("touchpad\ton\n")
want(a.can && a.on, "on: " + JSON.stringify(a))
a = parse("touchpad\toff\n")
want(a.can && !a.on, "off, and it can be switched: " + JSON.stringify(a))
a = parse("touchpad\tnone\n")
want(!a.can && a.on, "no touchpad: nothing to switch, and never shown as off")
a = parse("fail\tno\n")
want(!a.can && a.on, "an odd answer is no touchpad")
if (bad) process.exit(1)
console.log("touchpad: all good")
