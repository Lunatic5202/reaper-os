// A panel's frame in pixel art: ink inside a one-pixel stone edge, with the
// corners stepped like an old game's menu instead of smoothly rounded, and a
// lighter lip under the top edge. Every panel, tile and button draws its
// corners with this, so they all match. Pure QtQuick, plain rectangles.
import QtQuick

Item {
    id: f
    property int k: 2                      // screen pixels per art pixel
    // How far each of the top rows is pulled in, in art pixels: the corner.
    property var steps: [3, 1, 1]
    property color fill: "#131217"
    property color edge: "#5d534f"
    property color lip: "#24262d"          // "transparent" for none
    property int lipRow: 1                 // 0 puts it on the top edge itself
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
