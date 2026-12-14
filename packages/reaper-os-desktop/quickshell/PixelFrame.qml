// A panel's frame in pixel art: ink inside a one-pixel stone edge, with the
// corners stepped like an old game's menu instead of smoothly rounded, and a
// lighter lip under the top edge. Every panel, tile and button draws its
// corners with this, so they all match. Pure QtQuick, plain rectangles.
// A big panel (three corner steps) is also carved: the stone rim is bevelled,
// light along the top and dark along the bottom and right, a rivet sits in
// each corner, and iron straps hold the rim at the top and bottom like the
// binding of an old book or a crypt door.
import QtQuick

Item {
    id: f
    property real k: 2                      // screen pixels per art pixel
    // How far each of the top rows is pulled in, in art pixels: the corner.
    property var steps: [3, 1, 1]
    property color fill: "#131217"
    property color edge: "#5d534f"
    property color lip: "#24262d"          // "transparent" for none
    property int lipRow: 1                 // 0 puts it on the top edge itself
    property bool carved: steps.length >= 3
    property color shade: "#3b3533"        // the rim's lower, unlit side
    property color crest: "#87776d"        // the rim's top, where light falls
    property color iron: "#2f3641"
    anchors.fill: parent

    readonly property int cols: Math.round(width / k)
    readonly property int rows: Math.round(height / k)
    function inset(i) { return i >= 0 && i < steps.length ? steps[i] : 0 }

    // Rows as [x, y, width, height, colour] in art pixels.
    readonly property var parts: {
        const W = cols, H = rows, n = steps.length, out = []
        if (W < 2 * (n + 1) || H < 2 * (n + 1)) return [[0, 0, W, H, edge]]
        for (let i = 0; i < n; i++) {                       // the outline's shape
            out.push([inset(i), i, W - 2 * inset(i), 1, i === 0 && lipRow === 0 && lip.a > 0 ? lip : edge])
            out.push([inset(i), H - 1 - i, W - 2 * inset(i), 1, edge])
        }
        out.push([0, n, W, H - 2 * n, edge])
        for (let i = 1; i <= n; i++) {                      // the ink inside it
            const l = Math.max(inset(i) + 1, inset(i - 1), inset(i + 1))
            const c = i === 1 && lipRow === 1 && lip.a > 0 ? lip : fill
            out.push([l, i, W - 2 * l, 1, c])
            out.push([l, H - 1 - i, W - 2 * l, 1, fill])
        }
        out.push([1, n + 1, W - 2, H - 2 * n - 2, fill])
        if (!carved || W < 40 || H < 30) return out
        const inner = i => Math.max(inset(i) + 1, inset(i - 1), inset(i + 1))
        // The rim is two pixels of stone. Its outer pixel is lit along the top
        // and in shadow down the right and along the bottom...
        out.push([W - 1, n, 1, H - 2 * n, shade])
        for (let i = 0; i < n; i++) out.push([inset(i) + (i ? 0 : 1), H - 1 - i, W - 2 * inset(i) - (i ? 0 : 2), 1, shade])
        out.push([inset(0) + 1, 0, W - 2 * inset(0) - 2, 1, crest])
        // ...and its inner pixel is the stone's face, darker under the light.
        let r = 1
        while (r < n + 1 && inner(r) > 1) r++
        out.push([inner(1), 1, W - 2 * inner(1), 1, "#3b3533"])
        out.push([1, r, 1, H - 2 * r, "#3b3533"])
        out.push([inner(1), H - 2, W - 2 * inner(1), 1, "#1b1b21"])
        out.push([W - 2, r, 1, H - 2 * r, "#1b1b21"])
        // Inside the stone the ink falls into shadow for one pixel on top.
        out.push([inner(2), 2, W - 2 * inner(2), 1, "#0b0a0d"])
        // A rivet in each corner.
        function rivet(x, y) {
            out.push([x, y, 2, 2, "#3d4450"]); out.push([x, y, 1, 1, "#7a7c81"]); out.push([x + 1, y + 1, 1, 1, "#24262d"])
        }
        rivet(3, 3); rivet(W - 5, 3); rivet(3, H - 5); rivet(W - 5, H - 5)
        // Iron straps over the rim, a quarter of the way in from each side.
        for (const sx of [Math.round(W * 0.22), Math.round(W * 0.78) - 6]) {
            for (const top of [true, false]) {
                const y = top ? 0 : H - 3
                out.push([sx, y, 6, 3, iron])
                out.push([sx, y, 1, 3, "#4d535d"])
                out.push([sx + 5, y, 1, 3, "#1b1b21"])
                out.push([sx + 1, y + 1, 1, 1, "#7a7c81"])
                out.push([sx + 4, y + 1, 1, 1, "#7a7c81"])
            }
        }
        return out
    }
    Repeater {
        model: f.parts
        Rectangle {
            required property var modelData
            x: modelData[0] * f.k; y: modelData[1] * f.k
            width: modelData[2] * f.k; height: modelData[3] * f.k
            color: modelData[4]
        }
    }
}
