// The pure parts of Resume.qml (last session's apps), run in node:
// node tests/test-resume.js packages/reaper-os-desktop/quickshell/Resume.qml
const fs = require("fs")
const src = fs.readFileSync(process.argv[2], "utf8")
// Pull "function NAME(...) { ... }" out by matching braces.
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
const most = +src.match(/readonly property int most: (\d+)/)[1]
const code = ["parse", "format", "body"].map(grab).join("\n")
const { parse, format, body } = new Function("most", code + "\nreturn { parse, format, body }")(most)
let bad = 0
const want = (ok, what) => { if (!ok) { bad++; console.log("FAIL " + what) } }
const p = parse("2 firefox.desktop\n2 firefox.desktop\n1 org.gnome.Nautilus.desktop\n\n0 bad.desktop\n3 ../../etc/x\n3 a b\n100 big.desktop\n4 foot.desktop  \n")
want(JSON.stringify(p) === JSON.stringify([{ ws: 2, app: "firefox.desktop" }, { ws: 1, app: "org.gnome.Nautilus.desktop" }, { ws: 4, app: "foot.desktop" }]), "parse keeps good lines once: " + JSON.stringify(p))
want(format(p) === "2 firefox.desktop\n1 org.gnome.Nautilus.desktop\n4 foot.desktop\n", "format writes them back")
want(format([]) === "", "nothing open writes nothing")
want(JSON.stringify(parse(format(p))) === JSON.stringify(p), "a round trip keeps the list")
let many = ""; for (let k = 1; k <= 30; k++) many += "1 app" + k + ".desktop\n"
want(parse(many).length === most, "at most " + most + " apps come back")
want(body(["Firefox"]) === "Firefox", "one app")
want(body(["Firefox", "Files"]) === "Firefox and Files", "two apps")
want(body(["Firefox", "Files", "foot"]) === "Firefox, Files and foot", "three apps")
want(body(["Firefox", "Files", "foot", "GIMP", "mpv"]) === "Firefox, Files, foot and 2 more", "five apps: " + body(["Firefox", "Files", "foot", "GIMP", "mpv"]))
process.exit(bad ? 1 : 0)
