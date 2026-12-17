// The pure part of Airplane.qml (every radio off), run in node:
// node tests/test-airplane.js packages/reaper-os-desktop/quickshell/Airplane.qml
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
let a = parse("airplane\ton\n")
want(a.can && a.on, "on: " + JSON.stringify(a))
a = parse("airplane\toff\n")
want(a.can && !a.on, "off, and it can be: " + JSON.stringify(a))
a = parse("airplane\tnone\n")
want(!a.can && !a.on, "no radios, no airplane mode")
a = parse("fail\tno\n")
want(!a.can && !a.on, "an odd answer is no airplane mode")
if (bad) process.exit(1)
console.log("airplane: all good")
