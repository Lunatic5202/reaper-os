// Gear.qml's low-battery warning, run in node:
// node tests/test-gear.js packages/reaper-os-desktop/quickshell/Gear.qml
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
const sent = []
const gear = { devices: [], warned: {}, low: +src.match(/readonly property int low: (\d+)/)[1] }
const Quickshell = { execDetached: a => sent.push(a[a.indexOf("battery-low") + 1]) }
const make = new Function("gear", "Quickshell", "with (gear) {" + grab("seen") + "\n" + grab("level") + "\nreturn { seen, level } }")
const g = make(gear, Quickshell)
// "with" lets the functions read gear's fields; writes to devices and warned go through it too.
let bad = 0
const want = (ok, what) => { if (!ok) { bad++; console.log("FAIL " + what) } }
g.seen([{ name: "Bone Buds", battery: 40 }])
want(sent.length === 0 && g.level("Bone Buds") === 40 && g.level("Mouse") === -1, "40% says nothing; the level reads back")
g.seen([{ name: "Bone Buds", battery: 15 }])
want(sent.length === 1 && sent[0] === "Bone Buds is at 15%", "15% warns: " + sent)
g.seen([{ name: "Bone Buds", battery: 12 }])
g.seen([{ name: "Bone Buds", battery: 9 }])
want(sent.length === 1, "only once while it stays low")
g.seen([{ name: "Bone Buds", battery: 25 }])
g.seen([{ name: "Bone Buds", battery: 14 }])
want(sent.length === 1, "a little charge isn't enough to warn again")
g.seen([{ name: "Bone Buds", battery: 60 }])
g.seen([{ name: "Bone Buds", battery: 10 }])
want(sent.length === 2, "charged past 30% and low again warns again")
g.seen([])
g.seen([{ name: "Bone Buds", battery: 10 }])
want(sent.length === 3, "connected again while low warns again")
process.exit(bad ? 1 : 0)
