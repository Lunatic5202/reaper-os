// The pure part of Hush.qml (apps whose notifications stay off the screen), in node:
// node tests/test-hush.js packages/reaper-os-desktop/quickshell/Hush.qml
const fs = require("fs")
const src = fs.readFileSync(process.argv[2], "utf8")
function grab(name) {
    const at = src.indexOf("function " + name + "(")
    let i = src.indexOf("{", at), depth = 0
    for (; i < src.length; i++) {
        if (src[i] === "{") depth++
        else if (src[i] === "}" && --depth === 0) break
    }
    return src.slice(at, i + 1)
}
const make = new Function("apps", ["name", "can", "has", "holds", "parse"].map(grab).join("\n") +
    "\nreturn { name, can, has, holds, parse }")
let bad = 0
const want = (ok, what) => { if (!ok) { bad++; console.log("FAIL " + what) } }
let h = make([])
const read = h.parse("Discord\n\n  Slack  \nDiscord\nReaper OS\nevil\rname\n")
want(JSON.stringify(read) === '["Discord","Slack","evil name"]', "read back once each, trimmed, never Reaper OS: " + JSON.stringify(read))
want(!h.can("") && !h.can("  ") && !h.can("Reaper OS") && h.can("Firefox"), "an app with a name, not Reaper OS, can be hushed")
h = make(["Discord", "Slack"])
want(h.has("Discord") && h.has(" Slack ") && !h.has("Firefox"), "has")
want(h.holds("Discord", 1) && h.holds("Discord", 0), "a hushed app's normal and low ones stay off the screen")
want(!h.holds("Discord", 2), "its critical ones still come through")
want(!h.holds("Firefox", 1), "other apps come through")
if (bad) process.exit(1)
console.log("hush: all good")
