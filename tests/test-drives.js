// The pure parts of Drives.qml (safely remove a USB drive), run in node:
// node tests/test-drives.js packages/reaper-os-desktop/quickshell/Drives.qml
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
const { parse, safe } = new Function(["parse", "safe"].map(grab).join("\n") + "\nreturn { parse, safe }")()
let bad = 0
const want = (ok, what) => { if (!ok) { bad++; console.log("FAIL " + what) } }
const row = (path, pkname, mountpoint, label, hotplug, type) => ({ path, pkname, mountpoint, label, hotplug, rm: false, type })
const lsblk = rows => JSON.stringify({ blockdevices: rows })
const sys = [row("/dev/nvme0n1", null, null, null, false, "disk"), row("/dev/nvme0n1p2", "nvme0n1", "/", null, false, "part"),
             row("/dev/nvme0n1p3", "nvme0n1", "/run/media/ana/Data", "Data", false, "part")]
// One stick, one partition.
let p = parse(lsblk(sys.concat([row("/dev/sdb", null, null, null, true, "disk"), row("/dev/sdb1", "sdb", "/run/media/ana/KINGSTON", "KINGSTON", true, "part")])), "ana")
want(JSON.stringify(p) === '[{"drive":"/dev/sdb","name":"KINGSTON","parts":["/dev/sdb1"]}]', "one stick: " + JSON.stringify(p))
want(parse(lsblk(sys), "ana").length === 0, "an internal disk mounted under /run/media isn't offered")
// Two partitions on one drive: one entry, both unmounted.
p = parse(lsblk([row("/dev/sdc", null, null, null, true, "disk"), row("/dev/sdc1", "sdc", "/run/media/ana/BOOT", "BOOT", true, "part"),
                 row("/dev/sdc2", "sdc", "/run/media/ana/FILES", "FILES", true, "part")]), "ana")
want(p.length === 1 && p[0].name === "BOOT and FILES" && p[0].parts.join() === "/dev/sdc1,/dev/sdc2", "two parts, one drive: " + JSON.stringify(p))
// No label: the folder name. Whole-disk filesystem, lsblk's "1" for true.
p = parse(lsblk([{ path: "/dev/sdd", pkname: null, mountpoint: "/run/media/ana/7A2B-11C0", label: null, hotplug: "1", rm: "0", type: "disk" }]), "ana")
want(p.length === 1 && p[0].name === "7A2B-11C0" && p[0].drive === "/dev/sdd" && p[0].parts[0] === "/dev/sdd", "no label, no partitions: " + JSON.stringify(p))
// A locked volume inside a partition walks up to the disk.
p = parse(lsblk([row("/dev/sde", null, null, null, true, "disk"), row("/dev/sde1", "sde", null, null, true, "part"),
                 row("/dev/mapper/luks-1", "sde1", "/run/media/ana/Secret", "Secret", false, "crypt")]), "ana")
want(p.length === 1 && p[0].drive === "/dev/sde" && p[0].parts[0] === "/dev/mapper/luks-1", "a locked volume: " + JSON.stringify(p))
// Someone else's mount, or not under /run/media, or junk.
want(parse(lsblk([row("/dev/sdf1", null, "/run/media/bob/X", "X", true, "part")]), "ana").length === 0, "another user's drive isn't offered")
want(parse(lsblk([row("/dev/sdf1", null, "/mnt/x", "X", true, "part")]), "ana").length === 0, "a mount elsewhere isn't offered")
want(parse("not json", "ana").length === 0 && parse("{}", "ana").length === 0 && parse(lsblk([row("/dev/sdb1", null, "/run/media//x", "x", true, "part")]), "").length === 0, "junk or no user reads as none")
want(safe("/dev/sdb1") && safe("/dev/mapper/luks-1") && safe("/dev/mmcblk0p1"), "device paths pass")
want(!safe("/dev/../etc") && !safe("sdb1") && !safe("/dev/sdb1; rm -rf ~") && !safe("/dev/a/b/c"), "anything else doesn't")
if (bad) process.exit(1)
console.log("drives: all good")
