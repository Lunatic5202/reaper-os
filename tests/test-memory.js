// The pure parts of Memory.qml (a word before memory runs out), run in node:
// node tests/test-memory.js packages/reaper-os-desktop/quickshell/Memory.qml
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
const names = ["parse", "pressure", "left", "judge", "heaviest", "size"]
const { parse, pressure, left, judge, heaviest, size } = new Function(names.map(grab).join("\n") + "\nreturn {" + names.join(",") + "}")()
let bad = 0
const want = (ok, what) => { if (!ok) { bad++; console.log("FAIL " + what) } }

const info = (avail, swapTotal, swapFree) => parse("MemTotal:       16000000 kB\nMemFree:          200000 kB\nMemAvailable:   " + avail + " kB\nSwapTotal:      " + swapTotal + " kB\nSwapFree:       " + swapFree + " kB\n")
want(parse("MemTotal:  800 kB\nnonsense\n").MemTotal === 800, "meminfo is read in kB")
want(pressure("some avg10=3.10 avg60=1 avg300=0 total=5\nfull avg10=24.50 avg60=2 avg300=0 total=9\n") === 24.5, "the full avg10 is read")
want(pressure("") === -1 && pressure("some avg10=3 avg60=1 avg300=0 total=5\n") === -1, "no pressure file says -1")
want(left(info(1000000, 8000000, 2000000)) === 2000000, "free memory plus half the free swap")
want(left(info(1000000, 0, 0)) === 1000000, "no swap, just free memory")
want(judge(info(8000000, 8000000, 8000000), 0, false) === false, "plenty left is not low")
want(judge(info(500000, 0, 0), 0, false) === true, "3% left with no swap is low")
want(judge(info(500000, 8000000, 600000), 0, false) === true, "little memory and little swap is low")
want(judge(info(500000, 8000000, 8000000), 0, false) === false, "little memory but plenty of swap is not low yet")
want(judge(info(4000000, 8000000, 8000000), 30, false) === true, "everything waiting on memory is low, whatever is free")
want(judge(info(1600000, 0, 0), 0, true) === true, "once low, 10% isn't enough to call it over")
want(judge(info(3200000, 0, 0), 0, true) === false, "20% back and no waiting is over")
want(judge(info(3200000, 0, 0), 10, true) === true, "still waiting on memory keeps it low")
want(judge({}, 0, false) === false, "an unreadable meminfo is never low")

const clients = JSON.stringify([
    { address: "0x5a1", pid: 1000, class: "firefox", title: "News", workspace: { id: 1 } },
    { address: "0x5a2", pid: 1000, class: "firefox", title: "Mail", workspace: { id: 2 } },
    { address: "0x5b1", pid: 2000, class: "foot", title: "~", workspace: { id: 3 } },
    { address: "bad", pid: 3000, class: "evil", title: "x" },
])
const ps = [
    " 900   1  50000 Hyprland",
    "1000 900 400000 firefox",
    "1001 1000 900000 Isolated Web Co",
    "1002 1000 700000 Isolated Web Co",
    "2000 900  30000 foot",
    "2001 2000  5000 bash",
    "2002 2001 600000 python3",
    "3000 900 9000000 evil",
    "4000   1 3000000 pipewire",
].join("\n")
const h = heaviest(clients + "\n@@\n" + ps + "\n")
want(h && h.pid === 1000 && h.name === "firefox", "a browser's tabs add up to the browser: " + JSON.stringify(h))
want(h && h.kb === 2000000, "its memory is every process under it: " + (h && h.kb))
want(h && h.windows.join(" ") === "0x5a1 0x5a2", "and every one of its windows")
const t = heaviest(clients + "\n@@\n" + ps.replace("900000 Isolated", "9000 Isolated").replace("700000 Isolated", "7000 Isolated") + "\n")
want(t && t.pid === 2000 && t.kb === 635000, "a program in a terminal counts toward the terminal: " + JSON.stringify(t))
want(heaviest("[]\n@@\n" + ps) === null, "no windows, nobody to name")
want(heaviest("not json\n@@\n" + ps) === null && heaviest("[]") === null, "a broken answer names nobody")
want(heaviest(JSON.stringify([{ address: "0x1", pid: 5, class: "a" }]) + "\n@@\n5 1 100 a\n6 7 900 b\n7 6 900 c\n").kb === 100, "a loop in the parents ends, and counts for nobody")
want(h && h.name !== "evil", "a window with a broken address is never offered for closing")
want(size(2000000) === "1.9 GB" && size(1048576) === "1 GB" && size(500000) === "488 MB" && size(12 * 1048576) === "12 GB" && size(10) === "1 MB", "sizes read plainly")
if (bad) process.exit(1)
console.log("memory: all good")
