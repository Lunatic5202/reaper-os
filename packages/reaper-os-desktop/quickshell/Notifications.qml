// Reaper OS notifications: the desktop's own notification server, so no other
// daemon is needed. New notifications stack in the top-right corner of the
// first screen as pixel cards with the reaper's portrait. Click one to dismiss
// it; hover to keep it. Critical ones stay until you dismiss them. While
// Quiet is on, only critical ones pop up; the others are counted as held.
// An app you've hushed (Hush.qml) goes straight to the dashboard's list.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications

Scope {
    id: root
    property string share: "/usr/share/reaper-os"
    readonly property int maxShown: 4
    // The card you're typing a reply on: the cards take the keyboard only then.
    property Item replyCard: null

    NotificationServer {
        id: server
        keepOnReload: false
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        imageSupported: false
        persistenceSupported: true
        inlineReplySupported: true
        onNotification: n => {
            History.add(n.appName, n.summary, n.body, root.urgencyOf(n))
            if (Hush.holds(n.appName, root.urgencyOf(n))) return
            if (root.isUpdate(n)) Reaper.cheer()
            else Reaper.notice(root.urgencyOf(n))
            Sound.play(root.urgencyOf(n) >= 2 ? "critical" : "notify", root.urgencyOf(n) >= 2)
            if (Quiet.active && root.urgencyOf(n) < 2) { Quiet.held += 1; return }
            n.tracked = true
        }
    }

    // reaper-update --notify's "A new Reaper OS is out": he's glad, not startled.
    function isUpdate(n) {
        const cat = n.hints ? n.hints["category"] : ""
        return n.appName === "Reaper OS" && (cat === "reaper.update" || (n.summary || "").indexOf("A new Reaper OS") === 0)
    }
    // Hush the card's app: its notifications on screen go, and you're told
    // once where they go now and how to let it back in.
    function hush(n) {
        const app = Hush.name(n.appName)
        Hush.set(app, true)
        for (const m of server.trackedNotifications.values.slice())
            if (m !== n && Hush.name(m.appName) === app && urgencyOf(m) < 2) m.dismiss()
        Quickshell.execDetached(["notify-send", "-a", "Reaper OS", "-i", "notification-disabled", "Hushed " + app,
            "Its notifications go to the dashboard's list now. Type hush in the launcher to let it back in."])
    }
    function urgencyOf(n) {
        if (n.urgency === NotificationUrgency.Critical) return 2
        if (n.urgency === NotificationUrgency.Low) return 0
        return 1
    }
    // Apps send a timeout in seconds or milliseconds depending on the server;
    // Quickshell reports seconds. 0 or less means "server decides".
    function timeoutOf(n) {
        if (urgencyOf(n) === 2) return 0
        const t = Number(n.expireTimeout)
        if (!(t > 0)) return urgencyOf(n) === 0 ? 4000 : 6500
        return t > 1000 ? t : t * 1000
    }

    PanelWindow {
        id: popups
        screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
        visible: server.trackedNotifications.values.length > 0
        anchors { top: true; right: true }
        margins { top: 12; right: 12 }
        implicitWidth: 360
        implicitHeight: Math.max(1, column.implicitHeight)
        color: "transparent"
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "reaper-notifications"
        WlrLayershell.keyboardFocus: root.replyCard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Column {
            id: column
            spacing: 8
            // When a card goes, the ones below glide up into its place.
            move: Transition { NumberAnimation { properties: "y"; duration: Motion.ms(180); easing.type: Easing.OutCubic } }
            Repeater {
                model: server.trackedNotifications
                NotificationCard {
                    id: card
                    fontFamily: Look.family; fontScale: Look.scale; fontBold: Look.bold
                    titleFamily: Look.titleFamily; titleScale: Look.titleScale
                    required property var modelData
                    required property int index
                    visible: index >= server.trackedNotifications.values.length - root.maxShown
                    portraitDir: root.share + "/notify"
                    animate: !Motion.reduced
                    summary: modelData.summary || ""
                    body: modelData.body || ""
                    appName: modelData.appName || ""
                    urgency: root.urgencyOf(modelData)
                    timeout: root.timeoutOf(modelData)
                    actions: modelData.actions
                    canHush: Hush.can(modelData.appName) && root.urgencyOf(modelData) < 2
                    onHushed: root.hush(modelData)
                    canReply: !!modelData.hasInlineReply
                    replyHint: modelData.inlineReplyPlaceholder || ""
                    onReplied: text => modelData.sendInlineReply(text)
                    onReplyingChanged: {
                        if (replying) { if (root.replyCard && root.replyCard !== card) root.replyCard.replying = false; root.replyCard = card }
                        else if (root.replyCard === card) root.replyCard = null
                    }
                    Component.onDestruction: if (root.replyCard === card) root.replyCard = null
                    onDismissed: modelData.dismiss()
                    onExpired: modelData.expire()
                }
            }
        }
    }
}
