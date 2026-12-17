// The pure part of ScreenTurn.qml (the screen's rotation on a 2-in-1), run in node:
// node tests/test-screenturn.js packages/reaper-os-desktop/quickshell/ScreenTurn.qml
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
let a = parse("rotation\tfree\n")
want(a.can && !a.locked, "free: " + JSON.stringify(a))
a = parse("rotation\tlocked\n")
want(a.can && a.locked, "locked: " + JSON.stringify(a))
a = parse("rotation\tnone\n")
want(!a.can && !a.locked, "no accelerometer, nothing to lock")
a = parse("")
want(!a.can, "nothing said, nothing shown")
if (bad) process.exit(1)
console.log("rotation: all good")
