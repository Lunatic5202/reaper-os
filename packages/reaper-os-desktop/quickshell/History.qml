// The notifications that came in this session, newest first, for the
// dashboard (Super+D). Only plain text is kept (who sent it, the title, the
// body and the time), at most 40, and only in memory: nothing is written to
// disk, and a restart starts the list empty. Held ones (while Quiet is on)
// are kept here too, so nothing is lost.
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: h
    property var items: []
    readonly property int limit: 40
    // How many came in since the dashboard was last opened.
    property int unseen: 0

    function add(app, summary, body, urgency) {
        const item = { app: String(app || ""), summary: String(summary || ""), body: String(body || ""),
                       urgency: urgency, at: new Date() }
        items = [item].concat(items).slice(0, limit)
        unseen += 1
    }
    function remove(i) {
        if (i < 0 || i >= items.length) return
        const next = items.slice()
        next.splice(i, 1)
        items = next
    }
    function clear() { items = []; unseen = 0 }
    function seen() { unseen = 0 }
}
