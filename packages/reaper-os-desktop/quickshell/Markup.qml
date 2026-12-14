// Mark up a screenshot: Super+Shift+M takes the last one, and a screenshot's
// notice has a "Mark up" button. Draw with a quill, a box or an arrow, hide
// what nobody should read under the veil (it's turned to coarse blocks, not
// blurred, so the words can't be got back), write a few words, and crop.
// Enter copies and saves it beside the original as "...-marked.png"; the
// original is never changed. Ctrl+Z takes a mark back, Ctrl+Shift+Z puts it
// back again, Esc leaves (twice if there are marks).
//   1-6 the tools, C the next colour, Tab or Left/Right move along the bar.
// Every stroke sits on the image's own pixel grid in square steps, so it
// reads like the rest of the desktop and not like a smooth felt pen.
// Pure QtQuick: Capture.qml wires it up, so it can be tested alone.
import QtQuick

FocusScope {
    id: m
    property string fontFamily: "monospace"
    property real fontScale: 1
    property string titleFamily: fontFamily
    property real titleScale: fontScale
    property bool fontBold: true
    property string barDir: "/usr/share/reaper-os/bar"
    property string file: ""
    readonly property string savePath: file.replace(/(-marked)?\.png$/i, "") + "-marked.png"
    property real reveal: 1
    property bool animate: true
    signal finished(string path, bool copy)
    signal closed()

    // -- what's drawn --
    readonly property var tools: [
        { id: "pen", name: "quill", hint: "drag to draw" },
        { id: "box", name: "box", hint: "drag a box around it" },
        { id: "arrow", name: "arrow", hint: "drag from the tail to the point" },
        { id: "veil", name: "veil", hint: "drag over what to hide; it can't be read back" },
        { id: "text", name: "words", hint: "click where the words go, Enter to set them" },
        { id: "crop", name: "crop", hint: "drag what to keep; a click keeps it all" }]
    readonly property var inks: ["#c7582e", "#ebcfb1", "#dcb57e", "#131217"]
    readonly property var inkNames: ["ember", "bone", "gold", "ink"]
    property int tool: 0
    property int ink: 0
    property var marks: []
    property var undone: []
    property var live: null
    property var typing: null           // { x, y } while words are being written
    property bool exporting: false
    property bool saving: false
    property bool warned: false
    property string message: ""
    property bool messageBad: false
    property int focusAt: -1            // keyboard place on the bar; -1 = the picture

    readonly property int imgW: photo.status === Image.Ready ? photo.implicitWidth : 0
    readonly property int imgH: photo.status === Image.Ready ? photo.implicitHeight : 0
    // A stroke is a square brush; about 5 pixels on a 1080p screen.
    readonly property int brush: Math.max(3, Math.round(Math.max(imgW, imgH) / 360))
    readonly property int block: Math.max(10, Math.round(Math.min(imgW, imgH) / 90))
    readonly property int textPx: Math.max(14, Math.round(imgH / 34 * fontScale))
    readonly property var crop: {
        let c = null
        for (const mk of marks) if (mk.kind === "crop") c = mk
        if (live && live.kind === "crop") c = live
        return c
    }
    readonly property bool dirty: marks.length > 0
    readonly property int marksCount: marks.length
    onMarksChanged: { canvas.requestPaint(); warned = false }
    onLiveChanged: canvas.requestPaint()

    function add(mk) { marks = marks.concat([mk]); undone = [] }
    function undo() {
        if (typing) { typing = null; typer.focus = false; m.forceActiveFocus(); return }
        if (!marks.length) return
        undone = undone.concat([marks[marks.length - 1]])
        marks = marks.slice(0, -1)
        say("took the last mark back")
    }
    function redo() {
        if (!undone.length) return
        marks = marks.concat([undone[undone.length - 1]])
        undone = undone.slice(0, -1)
    }
    function say(s, bad) { message = s; messageBad = !!bad; quiet.restart() }
    Timer { id: quiet; interval: 2600; onTriggered: m.message = "" }

    function pickTool(i) { commitTyping(); tool = i; say(tools[i].name + ": " + tools[i].hint) }
    function nextInk() { ink = (ink + 1) % inks.length; say(inkNames[ink]) }
    function leave() {
        if (typing) { typing = null; typer.focus = false; m.forceActiveFocus(); return }
        if (dirty && !warned) { warned = true; say("Esc again to leave without saving", true); return }
        closed()
    }

    // Marks land on whole pixels of the screenshot, even when fractional
    // scaling hands the pointer over at 79.94.
    function clampX(x) { return Math.max(0, Math.min(imgW, Math.round(x))) }
    function clampY(y) { return Math.max(0, Math.min(imgH, Math.round(y))) }
    function rectOf(mk) {
        const x = Math.min(mk.x1, mk.x2), y = Math.min(mk.y1, mk.y2)
        return { x: x, y: y, w: Math.abs(mk.x2 - mk.x1), h: Math.abs(mk.y2 - mk.y1) }
    }
    // The veil snaps to whole blocks of the image, so each block is one colour.
    function veilRect(mk) {
        const r = rectOf(mk), b = block
        const x = Math.floor(r.x / b) * b, y = Math.floor(r.y / b) * b
        const x2 = Math.min(Math.ceil((r.x + r.w) / b) * b, imgW), y2 = Math.min(Math.ceil((r.y + r.h) / b) * b, imgH)
        return { x: x, y: y, w: Math.max(b, x2 - x), h: Math.max(b, y2 - y) }
    }
    readonly property var veils: {
        const out = []
        for (const mk of marks) if (mk.kind === "veil") out.push(veilRect(mk))
        return out
    }
    readonly property var words: marks.filter(mk => mk.kind === "text")

    function press(x, y) {
        x = clampX(x); y = clampY(y)
        const id = tools[tool].id
        if (id === "text") { commitTyping(); typing = { x: x, y: y - textPx / 2 }; return }
        commitTyping()
        if (id === "pen") live = { kind: "pen", color: inks[ink], pts: [x, y] }
        else live = { kind: id, color: inks[ink], x1: x, y1: y, x2: x, y2: y }
    }
    function drag(x, y) {
        if (!live) return
        x = clampX(x); y = clampY(y)
        const l = Object.assign({}, live)
        if (l.kind === "pen") {
            const p = l.pts
            if (Math.abs(p[p.length - 2] - x) + Math.abs(p[p.length - 1] - y) < brush) return
            l.pts = p.concat([x, y])
        } else { l.x2 = x; l.y2 = y }
        live = l
    }
    function release() {
        if (!live) return
        const l = live
        live = null
        if (l.kind === "pen") { add(l); return }
        const r = rectOf(l)
        const tiny = r.w < 3 * brush && r.h < 3 * brush
        if (l.kind === "crop") {
            if (tiny) { if (crop) { add({ kind: "crop", whole: true }); say("keeping it all") } return }
            add(l)
            return
        }
        if (!tiny) add(l)
    }
    function commitTyping() {
        if (!typing) return
        const t = typer.text.trim()
        if (t.length) add({ kind: "text", color: inks[ink], x: typing.x, y: typing.y, text: t, px: textPx })
        typing = null
        typer.text = ""
        typer.focus = false
        m.forceActiveFocus()
    }

    // -- saving --
    readonly property var cropRect: crop && !crop.whole ? fitted(rectOf(crop)) : null
    // At 150% a grab can only come out at some widths (999 or 1001, never
    // 1000), so a crop that lands between grows by a pixel and the saved
    // picture is the crop, pixel for pixel.
    function fitted(r) {
        const grow = (at, n, max) => Math.round(unscaled(n) * scaleNow()) === n ? n : at + n + 1 <= max ? n + 1 : n - 1
        return { x: r.x, y: r.y, w: grow(r.x, r.w, imgW), h: grow(r.y, r.h, imgH) }
    }
    function scaleNow() {
        const w = Window.window
        return w && w.devicePixelRatio > 0 ? w.devicePixelRatio : 1
    }
    // A grab is made at the screen's scaling (1.25 times the size at 125%); the
    // saved picture keeps the screenshot's own pixels, so ask for the size
    // that the scaling brings back to them.
    function unscaled(n) {
        const d = scaleNow()
        if (d === 1) return n
        for (const c of [Math.round(n / d), Math.floor(n / d), Math.ceil(n / d)]) if (Math.round(c * d) === n) return c
        return Math.round(n / d)
    }
    function save(copy) {
        if (saving || imgW <= 0) return
        commitTyping()
        if (cropRect && (cropRect.w < 2 || cropRect.h < 2)) { say("the crop is too small", true); return }
        saving = true
        exporting = true
        const target = m.savePath
        const ok = sheet.grabToImage(res => {
            const done = res.saveToFile(target)
            m.exporting = false
            m.saving = false
            if (done) m.finished(target, copy)
            else m.say("couldn't save it there", true)
        }, Qt.size(unscaled(sheet.width), unscaled(sheet.height)))
        if (!ok) { exporting = false; saving = false; say("couldn't save it", true) }
    }

    // -- keys --
    Keys.onPressed: e => {
        const ctrl = e.modifiers & Qt.ControlModifier
        if (ctrl && e.key === Qt.Key_Z) { (e.modifiers & Qt.ShiftModifier) ? redo() : undo(); e.accepted = true }
        else if (ctrl && e.key === Qt.Key_Y) { redo(); e.accepted = true }
        else if (ctrl && e.key === Qt.Key_S) { save(false); e.accepted = true }
        else if (ctrl && e.key === Qt.Key_C) { save(true); e.accepted = true }
        else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_6) { pickTool(e.key - Qt.Key_1); e.accepted = true }
        else if (e.key === Qt.Key_C) { nextInk(); e.accepted = true }
        else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Right) { focusAt = (focusAt + 1) % bar.count; e.accepted = true }
        else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Left) { focusAt = (focusAt - 1 + bar.count) % bar.count; e.accepted = true }
        else if ((e.key === Qt.Key_Space || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && focusAt >= 0) { bar.press(focusAt); e.accepted = true }
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { save(true); e.accepted = true }
        else if (e.key === Qt.Key_Escape) { leave(); e.accepted = true }
    }

    opacity: Math.min(1, reveal * 1.4)
    Rectangle { anchors.fill: parent; color: "#0d0c10"; opacity: 0.93 }

    // -- the picture --
    Item {
        id: view
        readonly property int margin: 24
        width: m.width
        height: m.height - bar.height - 2 * margin
        readonly property real fit: m.imgW > 0 ? Math.min((width - 2 * margin) / m.imgW, (height - margin) / m.imgH, 1) : 1
        readonly property real ox: Math.round((width - m.imgW * fit) / 2)
        readonly property real oy: Math.round(margin + (height - margin - m.imgH * fit) / 2)
        readonly property bool cut: m.exporting && m.cropRect !== null

        Item {
            id: sheet
            objectName: "markup-sheet"
            x: view.ox + (view.cut ? m.cropRect.x * view.fit : 0)
            y: view.oy + (view.cut ? m.cropRect.y * view.fit : 0)
            width: view.cut ? Math.round(m.cropRect.w) : m.imgW
            height: view.cut ? Math.round(m.cropRect.h) : m.imgH
            clip: true
            transform: Scale { xScale: view.fit; yScale: view.fit }

            Item {
                id: stage
                x: view.cut ? -Math.round(m.cropRect.x) : 0
                y: view.cut ? -Math.round(m.cropRect.y) : 0
                width: m.imgW
                height: m.imgH

                Image {
                    id: photo
                    source: m.file ? "file://" + m.file : ""
                    cache: false
                    smooth: false
                    mipmap: false
                }
                // The veil: the picture under it drawn again from one pixel per
                // block, and never smoothed, so nothing of the words is left.
                Repeater {
                    model: m.veils
                    delegate: ShaderEffectSource {
                        required property var modelData
                        x: modelData.x; y: modelData.y
                        width: modelData.w; height: modelData.h
                        sourceItem: photo
                        sourceRect: Qt.rect(modelData.x, modelData.y, modelData.w, modelData.h)
                        textureSize: Qt.size(Math.round(modelData.w / m.block), Math.round(modelData.h / m.block))
                        smooth: false
                        mipmap: false
                    }
                }
                Canvas {
                    id: canvas
                    width: m.imgW
                    height: m.imgH
                    antialiasing: false
                    renderStrategy: Canvas.Cooperative
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        const all = m.live && m.live.kind !== "crop" && m.live.kind !== "veil" ? m.marks.concat([m.live]) : m.marks
                        for (const mk of all) {
                            if (mk.kind !== "pen" && mk.kind !== "box" && mk.kind !== "arrow") continue
                            // A shadow one step down and right, in ink, so a
                            // light mark still reads on a light page.
                            if (mk.color !== m.inks[3]) { ctx.fillStyle = "#131217"; m.stroke(ctx, mk, m.brush) }
                            ctx.fillStyle = mk.color
                            m.stroke(ctx, mk, 0)
                        }
                    }
                }
                // While the veil is dragged, just its outline, on the block grid.
                Rectangle {
                    readonly property var r: m.live && m.live.kind === "veil" ? m.veilRect(m.live) : null
                    visible: r !== null
                    x: r ? r.x : 0; y: r ? r.y : 0
                    width: r ? r.w : 0; height: r ? r.h : 0
                    color: "#60131217"
                    border.width: m.brush; border.color: "#dcb57e"
                }
                Repeater {
                    model: m.words
                    delegate: Text {
                        required property var modelData
                        x: modelData.x; y: modelData.y
                        text: modelData.text
                        color: modelData.color
                        style: Text.Outline
                        styleColor: modelData.color === m.inks[3] ? m.inks[1] : m.inks[3]
                        font.family: m.fontFamily; font.pixelSize: modelData.px
                        renderType: Text.NativeRendering
                    }
                }
                TextInput {
                    id: typer
                    objectName: "markup-typer"
                    visible: m.typing !== null
                    x: m.typing ? m.typing.x : 0
                    y: m.typing ? m.typing.y : 0
                    width: Math.max(contentWidth + 4, m.textPx)
                    color: m.inks[m.ink]
                    font.family: m.fontFamily; font.pixelSize: m.textPx
                    renderType: Text.NativeRendering
                    cursorDelegate: Rectangle { width: m.brush; color: m.inks[m.ink]; visible: typer.cursorVisible }
                    onVisibleChanged: if (visible) forceActiveFocus()
                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { m.commitTyping(); e.accepted = true }
                        else if (e.key === Qt.Key_Escape) { m.typing = null; typer.text = ""; typer.focus = false; m.forceActiveFocus(); e.accepted = true }
                    }
                }
            }
        }

        // The crop, shown by dimming what goes; never part of the saved picture.
        Item {
            visible: m.cropRect !== null && !m.exporting
            readonly property real cx: view.ox + (m.cropRect ? m.cropRect.x * view.fit : 0)
            readonly property real cy: view.oy + (m.cropRect ? m.cropRect.y * view.fit : 0)
            readonly property real cw: m.cropRect ? m.cropRect.w * view.fit : 0
            readonly property real ch: m.cropRect ? m.cropRect.h * view.fit : 0
            readonly property real iw: m.imgW * view.fit
            readonly property real ih: m.imgH * view.fit
            Rectangle { x: view.ox; y: view.oy; width: parent.iw; height: parent.cy - view.oy; color: "#c0131217" }
            Rectangle { x: view.ox; y: parent.cy + parent.ch; width: parent.iw; height: view.oy + parent.ih - parent.cy - parent.ch; color: "#c0131217" }
            Rectangle { x: view.ox; y: parent.cy; width: parent.cx - view.ox; height: parent.ch; color: "#c0131217" }
            Rectangle { x: parent.cx + parent.cw; y: parent.cy; width: view.ox + parent.iw - parent.cx - parent.cw; height: parent.ch; color: "#c0131217" }
            Rectangle { x: parent.cx - 2; y: parent.cy - 2; width: parent.cw + 4; height: parent.ch + 4; color: "transparent"; border.width: 2; border.color: "#dcb57e" }
        }

        MouseArea {
            x: view.ox; y: view.oy
            width: m.imgW * view.fit; height: m.imgH * view.fit
            cursorShape: m.tools[m.tool].id === "text" ? Qt.IBeamCursor : Qt.CrossCursor
            preventStealing: true
            onPressed: e => { m.focusAt = -1; m.press(e.x / view.fit, e.y / view.fit) }
            onPositionChanged: e => m.drag(e.x / view.fit, e.y / view.fit)
            onReleased: m.release()
        }
    }

    // -- the bar --
    function stroke(ctx, mk, off) {
        const s = brush
        if (mk.kind === "pen") {
            const p = mk.pts
            if (p.length === 2) cell(ctx, p[0], p[1], off)
            for (let i = 2; i < p.length; i += 2) line(ctx, p[i - 2], p[i - 1], p[i], p[i + 1], off)
        } else if (mk.kind === "box") {
            line(ctx, mk.x1, mk.y1, mk.x2, mk.y1, off); line(ctx, mk.x2, mk.y1, mk.x2, mk.y2, off)
            line(ctx, mk.x2, mk.y2, mk.x1, mk.y2, off); line(ctx, mk.x1, mk.y2, mk.x1, mk.y1, off)
        } else if (mk.kind === "arrow") {
            line(ctx, mk.x1, mk.y1, mk.x2, mk.y2, off)
            const dx = mk.x1 - mk.x2, dy = mk.y1 - mk.y2
            const len = Math.hypot(dx, dy)
            if (len < 1) return
            const head = Math.min(len * 0.6, 9 * s)
            for (const a of [0.55, -0.55]) {
                const c = Math.cos(a), si = Math.sin(a)
                const hx = mk.x2 + (dx * c - dy * si) / len * head
                const hy = mk.y2 + (dx * si + dy * c) / len * head
                line(ctx, mk.x2, mk.y2, hx, hy, off)
            }
        }
    }
    function cell(ctx, x, y, off) {
        const s = brush
        ctx.fillRect(Math.floor(x / s) * s + off, Math.floor(y / s) * s + off, s, s)
    }
    // A line in brush-sized steps on the image's grid (Bresenham).
    function line(ctx, x1, y1, x2, y2, off) {
        const s = brush
        let gx = Math.floor(x1 / s), gy = Math.floor(y1 / s)
        const ex = Math.floor(x2 / s), ey = Math.floor(y2 / s)
        const dx = Math.abs(ex - gx), dy = -Math.abs(ey - gy)
        const sx = gx < ex ? 1 : -1, sy = gy < ey ? 1 : -1
        let err = dx + dy
        for (let n = 0; n < 4096; n++) {
            ctx.fillRect(gx * s + off, gy * s + off, s, s)
            if (gx === ex && gy === ey) break
            const e2 = 2 * err
            if (e2 >= dy) { err += dy; gx += sx }
            if (e2 <= dx) { err += dx; gy += sy }
        }
    }

    Item {
        id: bar
        objectName: "markup-bar"
        // Two screen pixels per art pixel, or with fractional scaling the nearest
        // whole number of real pixels (3 at 125%), so every pixel stays even.
        readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
        readonly property int pad: 5
        readonly property int tile: 20
        readonly property int gap: 3
        readonly property int sw: 12
        readonly property int btnW: 34
        // tools, colours, then copy, save and leave
        readonly property var actions: [
            { id: "copy", name: "copy" }, { id: "save", name: "save" }, { id: "close", name: "leave" }]
        readonly property int count: m.tools.length + m.inks.length + actions.length
        readonly property int toolsW: m.tools.length * tile + (m.tools.length - 1) * gap
        readonly property int inksW: m.inks.length * sw + (m.inks.length - 1) * gap
        readonly property int actsW: actions.length * btnW + (actions.length - 1) * gap
        readonly property int artW: 2 * pad + toolsW + 8 + inksW + 8 + actsW
        readonly property int artH: pad + tile + 4 + 10 + pad
        width: artW * k
        height: artH * k
        x: Math.round((m.width - width) / 2)
        y: m.height - height - view.margin + Math.round((1 - m.reveal) * 8) * k
        function press(i) {
            const nt = m.tools.length, ni = m.inks.length
            if (i < nt) m.pickTool(i)
            else if (i < nt + ni) { m.ink = i - nt; m.say(m.inkNames[m.ink]) }
            else {
                const a = actions[i - nt - ni].id
                if (a === "copy") m.save(true)
                else if (a === "save") m.save(false)
                else m.leave()
            }
        }
        readonly property string hint: {
            const i = m.focusAt, nt = m.tools.length, ni = m.inks.length
            if (i >= 0 && i < nt) return m.tools[i].name + ": " + m.tools[i].hint
            if (i >= nt && i < nt + ni) return "draw in " + m.inkNames[i - nt]
            if (i >= nt + ni) {
                const a = actions[i - nt - ni].id
                return a === "copy" ? "save it and copy it, ready for Ctrl+V" : a === "save" ? "save it beside the screenshot" : "leave; the screenshot stays as it was"
            }
            return "1-6 tools  ·  C colour  ·  Ctrl+Z back  ·  Enter copies and saves"
        }

        PixelFrame { k: bar.k; fill: "#131217"; edge: "#5d534f" }
        TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds }

        Repeater {
            model: m.tools
            delegate: Item {
                id: t
                required property var modelData
                required property int index
                readonly property bool on: m.tool === index
                readonly property bool sel: m.focusAt === index
                objectName: "markup-" + modelData.id
                x: (bar.pad + index * (bar.tile + bar.gap)) * bar.k
                y: bar.pad * bar.k
                width: bar.tile * bar.k; height: bar.tile * bar.k
                PixelFrame { k: bar.k; fill: t.on ? "#24262d" : "#1b1b21"; edge: t.on ? "#c7582e" : t.sel ? "#87776d" : "#3a3a44" }
                Image {
                    source: "file://" + m.barDir + "/mk-" + t.modelData.id + ".png"
                    smooth: false
                    width: sourceSize.width * bar.k * 2; height: sourceSize.height * bar.k * 2
                    x: Math.round((bar.tile - sourceSize.width * 2) / 2) * bar.k
                    y: Math.round((bar.tile - sourceSize.height * 2) / 2) * bar.k
                    opacity: t.on ? 1 : 0.7
                }
                HoverHandler { onHoveredChanged: if (hovered) m.focusAt = t.index }
                TapHandler { onTapped: { m.focusAt = t.index; bar.press(t.index) } }
            }
        }
        Repeater {
            model: m.inks
            delegate: Item {
                id: sw
                required property var modelData
                required property int index
                readonly property int at: m.tools.length + index
                objectName: "markup-ink-" + m.inkNames[index]
                x: (bar.pad + bar.toolsW + 8 + index * (bar.sw + bar.gap)) * bar.k
                y: (bar.pad + (bar.tile - bar.sw) / 2) * bar.k
                width: bar.sw * bar.k; height: bar.sw * bar.k
                PixelFrame { k: bar.k; fill: sw.modelData; edge: m.ink === sw.index ? "#ebcfb1" : m.focusAt === sw.at ? "#87776d" : "#3a3a44" }
                HoverHandler { onHoveredChanged: if (hovered) m.focusAt = sw.at }
                TapHandler { onTapped: { m.focusAt = sw.at; bar.press(sw.at) } }
            }
        }
        Repeater {
            model: bar.actions
            delegate: Item {
                id: b
                required property var modelData
                required property int index
                readonly property int at: m.tools.length + m.inks.length + index
                readonly property bool sel: m.focusAt === at
                objectName: "markup-" + modelData.id
                x: (bar.pad + bar.toolsW + 8 + bar.inksW + 8 + index * (bar.btnW + bar.gap)) * bar.k
                y: (bar.pad + 3) * bar.k
                width: bar.btnW * bar.k; height: (bar.tile - 6) * bar.k
                PixelFrame { k: bar.k; fill: b.sel ? "#24262d" : "#1b1b21"; edge: b.sel ? "#c7582e" : "#3a3a44" }
                Text {
                    anchors.centerIn: parent
                    text: m.saving && b.modelData.id !== "close" ? "..." : b.modelData.name
                    color: b.sel ? "#ebcfb1" : "#87776d"
                    font.family: m.fontFamily; font.pixelSize: Math.round(10 * m.fontScale)
                    renderType: Text.NativeRendering
                }
                HoverHandler { onHoveredChanged: if (hovered) m.focusAt = b.at }
                TapHandler { onTapped: { m.focusAt = b.at; bar.press(b.at) } }
            }
        }
        Text {
            objectName: "markup-hint"
            x: bar.pad * bar.k; y: (bar.pad + bar.tile + 3) * bar.k
            width: (bar.artW - 2 * bar.pad) * bar.k
            elide: Text.ElideRight
            text: m.message || bar.hint
            color: m.message ? (m.messageBad ? "#c7582e" : "#ebcfb1") : "#5d534f"
            font.family: m.fontFamily; font.pixelSize: Math.round(10 * m.fontScale)
            renderType: Text.NativeRendering
        }
    }
}
