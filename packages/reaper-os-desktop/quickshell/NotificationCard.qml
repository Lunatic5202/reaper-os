// One notification, drawn as a pixel-art panel: a notched frame two screen
// pixels to the art pixel, the reaper's portrait on the left (calm, sleepy or
// alert to match the urgency), the text in the moodboard's cream and taupe, and
// a line of fire along the bottom that burns down as the notification ages.
// It slides in from the right and, when dismissed or burnt out, slides back
// out before it goes, so the cards below glide up instead of jumping.
// Pure QtQuick, so it can be previewed without Quickshell.
import QtQuick

Item {
    id: card
    property string summary: ""
    property string body: ""
    property string appName: ""
    property int urgency: 1            // 0 low, 1 normal, 2 critical
    property var actions: []           // [{ text, invoke() }]
    property real timeout: 6000        // ms; 0 = stays until dismissed
    property string portraitDir: "/usr/share/reaper-os/notify"
    property bool animate: true
    signal dismissed()
    signal expired()

    readonly property int k: 2         // screen pixels per art pixel
    readonly property color ink: "#131217"
    readonly property color edge: urgency === 2 ? "#c7582e" : urgency === 0 ? "#2f3641" : "#5d534f"
    readonly property color hi: urgency === 2 ? "#e8803f" : "#87776d"
    readonly property string portrait: urgency === 2 ? "critical" : urgency === 0 ? "low" : "normal"

    width: 180 * k
    height: Math.max(portraitBox.height, textCol.implicitHeight) + 12 * k + (actionRow.visible ? actionRow.height + 4 * k : 0)

    // Slide in from the right in whole art pixels.
    property real slide: animate ? width : 0
    Component.onCompleted: slide = 0
    Behavior on slide { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    transform: Translate { x: Math.round(card.slide / card.k) * card.k }

    // Leaving: slide out, then tell the server.
    property bool leaving: false
    function leave(how) {
        if (leaving) return
        leaving = true
        fuse.stop()
        outro.how = how
        outro.start()
    }
    SequentialAnimation {
        id: outro
        property string how: "dismiss"
        NumberAnimation { target: card; property: "slide"; to: card.width + 12; duration: card.animate ? 160 : 0; easing.type: Easing.InCubic }
        ScriptAction { script: outro.how === "expire" ? card.expired() : card.dismissed() }
    }

    // -- the frame: edges leave the four corner pixels empty (notched) --
    Rectangle { x: k; y: k; width: parent.width - 2 * k; height: parent.height - 2 * k; color: card.ink }
    Rectangle { x: k; y: 0; width: parent.width - 2 * k; height: k; color: card.edge }
    Rectangle { x: k; y: parent.height - k; width: parent.width - 2 * k; height: k; color: card.edge }
    Rectangle { x: 0; y: k; width: k; height: parent.height - 2 * k; color: card.edge }
    Rectangle { x: parent.width - k; y: k; width: k; height: parent.height - 2 * k; color: card.edge }
    // A lit top edge, one art pixel, where the moon catches it.
    Rectangle { x: 2 * k; y: k; width: parent.width - 4 * k; height: k; color: "#24262d" }

    // -- the portrait: a 32x28 two-frame sheet --
    Item {
        id: portraitBox
        x: 4 * k; y: 4 * k
        width: 32 * k; height: 28 * k
        clip: true
        property int frame: 0
        Image {
            source: "file://" + card.portraitDir + "/portrait-" + card.portrait + ".png"
            smooth: false
            width: sourceSize.width * card.k
            height: sourceSize.height * card.k
            x: -portraitBox.frame * 32 * card.k
        }
        // Normal: blinks now and then. Low: dozes. Critical: eyes flare.
        Timer {
            running: card.visible && card.urgency !== 0
            repeat: true
            interval: card.urgency === 2 ? 450 : (portraitBox.frame ? 160 : 2800)
            onTriggered: portraitBox.frame = 1 - portraitBox.frame
        }
        Rectangle {   // a one-pixel inner frame
            anchors.fill: parent
            color: "transparent"
            border.color: "#0b0a0d"
            border.width: card.k
        }
    }

    Column {
        id: textCol
        x: portraitBox.x + portraitBox.width + 5 * k
        y: 4 * k
        width: card.width - x - 5 * k
        spacing: k
        Text {
            width: parent.width
            text: card.appName.toUpperCase()
            visible: text.length > 0
            color: card.hi
            font.family: "monospace"
            font.pixelSize: 10
            font.letterSpacing: 1
            elide: Text.ElideRight
            renderType: Text.NativeRendering
        }
        Text {
            width: parent.width
            text: card.summary
            color: "#ebcfb1"
            font.family: "monospace"
            font.pixelSize: 13
            font.bold: true
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            renderType: Text.NativeRendering
        }
        Text {
            width: parent.width
            text: card.body
            visible: text.length > 0
            color: "#ab9a8c"
            font.family: "monospace"
            font.pixelSize: 12
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            textFormat: Text.PlainText
            renderType: Text.NativeRendering
        }
    }

    // Actions: small pixel buttons under the text.
    Row {
        id: actionRow
        x: textCol.x
        y: Math.max(portraitBox.y + portraitBox.height, textCol.y + textCol.implicitHeight) + 3 * k
        spacing: 3 * k
        visible: card.actions && card.actions.length > 0
        height: 11 * k
        Repeater {
            model: card.actions
            Item {
                required property var modelData
                width: label.implicitWidth + 8 * k
                height: 11 * k
                Rectangle { anchors.fill: parent; anchors.margins: 0; color: hover.hovered ? "#3a3236" : "#24262d" }
                Rectangle { x: 0; y: 0; width: parent.width; height: card.k; color: "#5d534f" }
                Rectangle { x: 0; y: parent.height - card.k; width: parent.width; height: card.k; color: "#0b0a0d" }
                Text {
                    id: label
                    anchors.centerIn: parent
                    text: modelData.text
                    color: "#ebcfb1"
                    font.family: "monospace"
                    font.pixelSize: 11
                    renderType: Text.NativeRendering
                }
                HoverHandler { id: hover }
                TapHandler { onTapped: modelData.invoke() }
            }
        }
    }

    // The fuse: a line of fire along the bottom edge that burns down in art pixels.
    property real remaining: 1
    Rectangle {
        visible: card.timeout > 0
        x: 2 * k
        y: card.height - 2 * k
        width: Math.round((card.width - 4 * k) * card.remaining / card.k) * card.k
        height: k
        color: card.urgency === 2 ? "#e8803f" : "#8f3c29"
        // A spark where it's burning, which stops while you hover.
        Rectangle {
            x: parent.width - card.k; y: -card.k
            width: card.k; height: card.k
            visible: card.animate && !hoverAll.hovered && card.remaining > 0 && card.spark
            color: "#f6b46a"
        }
    }
    property bool spark: false
    Timer { interval: 120; repeat: true; running: card.animate && card.visible && card.timeout > 0 && !hoverAll.hovered; onTriggered: card.spark = Math.random() < 0.6 }
    NumberAnimation on remaining {
        id: fuse
        running: card.timeout > 0
        from: 1; to: 0
        duration: Math.max(1, card.timeout)
        paused: hoverAll.hovered
        onFinished: card.leave("expire")
    }

    HoverHandler { id: hoverAll }
    TapHandler {
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onTapped: card.leave("dismiss")
    }
}
