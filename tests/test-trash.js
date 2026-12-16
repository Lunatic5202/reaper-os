// The pure parts of Trash.qml (empty the trash from the launcher), run in node:
// node tests/test-trash.js packages/reaper-os-desktop/quickshell/Trash.qml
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
const code = ["parse", "size", "things", "hint"].map(grab).join("\n")
const { parse, size, things, hint } = new Function(code + "\nreturn { parse, size, things, hint }")()
let bad = 0
const want = (ok, what) => { if (!ok) { bad++; console.log("FAIL " + what) } }
want(JSON.stringify(parse("3 8000\n")) === '{"count":3,"bytes":8000}', "parse reads the count and the bytes")
want(parse("").count === 0 && parse("x y").count === 0 && parse("-1 5").count === 0, "anything else reads as empty")
want(size(0) === "0 KB" && size(-5) === "0 KB", "nothing is 0 KB")
want(size(100) === "1 KB", "a few bytes round up to 1 KB, not 0")
want(size(8000) === "8 KB", "8000 bytes: " + size(8000))
want(size(1536 * 1024) === "1.5 MB", "1.5 MB: " + size(1536 * 1024))
want(size(2 * 1024 * 1024) === "2 MB", "2 MB, no .0: " + size(2 * 1024 * 1024))
want(size(340 * 1024 * 1024) === "340 MB", "340 MB: " + size(340 * 1024 * 1024))
want(size(3.2 * 1024 ** 3) === "3.2 GB", "3.2 GB: " + size(3.2 * 1024 ** 3))
want(things(1) === "1 thing" && things(12) === "12 things", "one thing, many things")
want(hint(2, 3 * 1024 * 1024) === "2 things, 3 MB; they can't come back", "the launcher's hint: " + hint(2, 3 * 1024 * 1024))
if (bad) process.exit(1)
console.log("trash: all good")
