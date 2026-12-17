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
    // Fonts and text size from Look.qml, through the window that holds
    // this; plain monospace when it is shown on its own.
    property string fontFamily: "monospace"
    property real fontScale: 1
    property string titleFamily: fontFamily
    property real titleScale: fontScale
    // Pixel fonts have no bold, and a made-up one smears them.
    property bool fontBold: true
    property string summary: ""
    property string body: ""
    property string appName: ""
    property int urgency: 1            // 0 low, 1 normal, 2 critical
    property var actions: []           // [{ text, invoke() }]
    property real timeout: 6000        // ms; 0 = stays until dismissed
    property string portraitDir: "/usr/share/reaper-os/notify"
    property bool animate: true
    property bool canHush: false
    // A chat app's quick reply: "reply" opens a line to type in, Enter sends.
    property bool canReply: false
    property string replyHint: ""
    property bool replying: false
    signal dismissed()
    signal hushed()
    signal replied(string text)
    signal expired()

    // Screen pixels per art pixel: 2, or with fractional scaling the nearest
    // whole number of real pixels (3 at 125%), so every pixel stays even.
    readonly property real k: { const w = Window.window; const d = Math.max(1, (w && w.devicePixelRatio > 0 ? w.devicePixelRatio : Screen.devicePixelRatio) || 1); return Math.max(2, Math.round(2 * d)) / d }
    readonly property color ink: "#131217"
    readonly property color edge: urgency === 2 ? "#c7582e" : urgency === 0 ? "#2f3641" : "#5d534f"
    readonly property color hi: urgency === 2 ? "#e8803f" : "#87776d"
    readonly property string portrait: urgency === 2 ? "critical" : urgency === 0 ? "low" : "normal"

    width: 180 * k
    height: Math.max(portraitBox.height, textCol.implicitHeight) + 12 * k + (actionRow.visible ? actionRow.height + 4 * k : 0)
            + (replyBox.visible ? replyBox.height + 4 * k : 0)
    onReplyingChanged: if (replying) replyInput.forceActiveFocus(); else replyInput.text = ""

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

    // -- the frame: stepped corners, and a lit top edge where the moon catches it --
    PixelFrame { k: card.k; fill: card.ink; edge: card.edge }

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
            width: parent.width - (hushLink.visible ? hushLink.width + 4 * k : 0)
            text: card.appName.toUpperCase()
            visible: text.length > 0
            color: card.hi
            font.family: card.fontFamily
            font.pixelSize: Math.round(10 * card.fontScale)
            font.letterSpacing: 1
            elide: Text.ElideRight
            renderType: Text.NativeRendering
        }
        Text {
            width: parent.width
            text: card.summary
            color: "#ebcfb1"
            font.family: card.fontFamily
            font.pixelSize: Math.round(13 * card.fontScale)
            font.bold: card.fontBold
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
            font.family: card.fontFamily
            font.pixelSize: Math.round(12 * card.fontScale)
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            textFormat: Text.PlainText
            renderType: Text.NativeRendering
        }
    }

    // "hush", while you hover: no more pop-ups from this app.
    Text {
        id: hushLink
        objectName: "hush"
        x: textCol.x + textCol.width - width
        y: textCol.y
        visible: card.canHush && hoverAll.hovered && !card.leaving
        text: "hush"
        color: hushHover.hovered ? "#ebcfb1" : card.hi
        font.family: card.fontFamily
        font.pixelSize: Math.round(10 * card.fontScale)
        font.underline: hushHover.hovered
        renderType: Text.NativeRendering
        HoverHandler { id: hushHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: { card.hushed(); card.leave("dismiss") } }
    }

    // Actions: small pixel buttons under the text.
    Row {
        id: actionRow
        x: textCol.x
        y: Math.max(portraitBox.y + portraitBox.height, textCol.y + textCol.implicitHeight) + 3 * k
        spacing: 3 * k
        visible: ((card.actions && card.actions.length > 0) || card.canReply) && !card.replying
        height: 11 * k
        Item {
            objectName: "reply"
            visible: card.canReply
            width: replyLabel.implicitWidth + 8 * k
            height: 11 * k
            PixelFrame { k: card.k; steps: [1]; fill: replyHover.hovered ? "#3b3533" : "#24262d"; edge: fill; lip: "#5d534f"; lipRow: 0 }
            Text {
                id: replyLabel
                anchors.centerIn: parent
                text: "reply"
                color: "#ebcfb1"
                font.family: card.fontFamily
                font.pixelSize: Math.round(11 * card.fontScale)
                renderType: Text.NativeRendering
            }
            HoverHandler { id: replyHover }
            // On the press, so the card's own tap sees it and stays.
            TapHandler { onPressedChanged: if (pressed) card.replying = true }
        }
        Repeater {
            model: card.actions
            Item {
                required property var modelData
                width: label.implicitWidth + 8 * k
                height: 11 * k
                PixelFrame { k: card.k; steps: [1]; fill: hover.hovered ? "#3b3533" : "#24262d"; edge: fill; lip: "#5d534f"; lipRow: 0 }
                Text {
                    id: label
                    anchors.centerIn: parent
                    text: modelData.text
                    color: "#ebcfb1"
                    font.family: card.fontFamily
                    font.pixelSize: Math.round(11 * card.fontScale)
                    renderType: Text.NativeRendering
                }
                HoverHandler { id: hover }
                TapHandler { onTapped: modelData.invoke() }
            }
        }
    }

    // The line you type a reply in: Enter sends it, Esc puts it away.
    Item {
        id: replyBox
        objectName: "reply-box"
        x: textCol.x
        y: Math.max(portraitBox.y + portraitBox.height, textCol.y + textCol.implicitHeight) + 3 * k
        width: card.width - x - 5 * k
        height: 13 * k
        visible: card.replying
        PixelFrame { k: card.k; steps: [1]; fill: "#1f1d22"; edge: "#3b3533" }
        TextInput {
            id: replyInput
            objectName: "reply-input"
            x: 4 * card.k; y: Math.round((parent.height - height) / 2)
            width: parent.width - 8 * card.k
            clip: true
            color: "#ebcfb1"
            selectionColor: "#5d534f"
            selectedTextColor: "#ebcfb1"
            font.family: card.fontFamily
            font.pixelSize: Math.round(12 * card.fontScale)
            renderType: Text.NativeRendering
            cursorDelegate: Rectangle { width: card.k; color: "#c7582e"; visible: replyInput.activeFocus }
            Keys.onReturnPressed: card.send()
            Keys.onEnterPressed: card.send()
            Keys.onEscapePressed: card.replying = false
            Text {
                visible: !replyInput.text.length
                text: card.replyHint || "reply, then Enter"
                color: "#6b5f59"
                font: replyInput.font
                renderType: Text.NativeRendering
            }
        }
    }
    function send() {
        const t = replyInput.text.trim()
        if (!t.length || leaving) return
        replied(t)
        leave("dismiss")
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
        paused: card.timeout > 0 && (hoverAll.hovered || card.replying)
        onFinished: card.leave("expire")
    }

    HoverHandler { id: hoverAll }
    TapHandler {
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onTapped: if (!card.replying) card.leave("dismiss")
    }
}
