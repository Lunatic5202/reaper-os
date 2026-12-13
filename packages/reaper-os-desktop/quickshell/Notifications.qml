// Reaper OS notifications: the desktop's own notification server, so no other
// daemon is needed. New notifications stack in the top-right corner of the
// first screen as pixel cards with the reaper's portrait. Click one to dismiss
// it; hover to keep it. Critical ones stay until you dismiss them. While
// Quiet is on, only critical ones pop up; the others are counted as held.
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications

Scope {
    id: root
    property string share: "/usr/share/reaper-os"
    readonly property int maxShown: 4

    NotificationServer {
        id: server
        keepOnReload: false
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: false
        imageSupported: false
        persistenceSupported: true
        onNotification: n => {
            if (root.isUpdate(n)) Reaper.cheer()
            else Reaper.notice(root.urgencyOf(n))
            Sound.play(root.urgencyOf(n) >= 2 ? "critical" : "notify", root.urgencyOf(n) >= 2)
            History.add(n.appName, n.summary, n.body, root.urgencyOf(n))
            if (Quiet.active && root.urgencyOf(n) < 2) { Quiet.held += 1; return }
            n.tracked = true
        }
    }

    // reaper-update --notify's "A new Reaper OS is out": he's glad, not startled.
    function isUpdate(n) {
        const cat = n.hints ? n.hints["category"] : ""
        return n.appName === "Reaper OS" && (cat === "reaper.update" || (n.summary || "").indexOf("A new Reaper OS") === 0)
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
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Column {
            id: column
            spacing: 8
            // When a card goes, the ones below glide up into its place.
            move: Transition { NumberAnimation { properties: "y"; duration: Motion.ms(180); easing.type: Easing.OutCubic } }
            Repeater {
                model: server.trackedNotifications
                NotificationCard {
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
                    onDismissed: modelData.dismiss()
                    onExpired: modelData.expire()
                }
            }
        }
    }
}
