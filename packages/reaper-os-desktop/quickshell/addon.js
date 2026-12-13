// Hands an add-on's item what it asks for: every property in NAMES that the
// item declares is bound to the same property of `from`, so a new font or
// text size reaches add-ons at once. Properties it doesn't declare are skipped.
var NAMES = ["fontFamily", "titleFamily", "fontScale", "fontBold", "pixel", "barHeight", "colors", "animate"]

function give(item, from) {
    if (!item) return
    for (const n of NAMES) {
        if (item[n] === undefined || from[n] === undefined) continue
        try { item[n] = Qt.binding(function () { return from[n] }) } catch (e) { console.warn("add-on:", n, e) }
    }
}

// Calls `then` when the item emits `signalName`, if it has that signal.
function on(item, signalName, then) {
    if (item && item[signalName] && item[signalName].connect) item[signalName].connect(then)
}
