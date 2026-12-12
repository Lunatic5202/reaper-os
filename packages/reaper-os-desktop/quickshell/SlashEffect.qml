// The slash itself, as a plain QtQuick item (no Quickshell types), so it can be
// previewed and tested outside a session. Run it by animating `progress` 0 -> 1.
import QtQuick

Item {
    id: root
    property real progress: 0
    // The cut, in 0..1 screen units: high left to low right, like a downstroke.
    property point slashA: Qt.point(0.06, 0.16)
    property point slashB: Qt.point(0.94, 0.86)
    property url coverSource: Qt.resolvedUrl("cover.png")
    // The cover is pixel art drawn at 480x270 and scaled 4x for 1920x1080.
    // One art pixel on this screen, when the cover fills it the way a wallpaper would:
    readonly property real artPixel: 4 * Math.max(width / 1920, height / 1080)

    // The cover fills the screen the way a wallpaper would (crop, keep aspect).
    Image {
        id: coverImage
        anchors.fill: parent
        source: root.coverSource
        fillMode: Image.PreserveAspectCrop
        smooth: false
        visible: false
    }
    ShaderEffectSource {
        id: coverTex
        sourceItem: coverImage
        hideSource: true
        visible: false
    }
    // Seamless noise; the shader wraps lookups itself, so the plain image will do.
    Image {
        id: noiseImage
        source: Qt.resolvedUrl("noise.png")
        smooth: true
        visible: false
    }

    // A short, hard shake when the blade lands.
    readonly property real kick: Math.max(0, 1 - Math.abs(progress - 0.17) / 0.06)

    ShaderEffect {
        id: fx
        width: parent.width
        height: parent.height
        // The shake moves in whole art pixels so the picture never blurs.
        x: Math.round(root.kick * 2.4 * Math.sin(root.progress * 420)) * root.artPixel
        y: Math.round(root.kick * 1.6 * Math.cos(root.progress * 510)) * root.artPixel
        property real progress: root.progress
        property real aspect: width / Math.max(1, height)
        property point slashA: root.slashA
        property point slashB: root.slashB
        property size grid: Qt.size(width / Math.max(1, root.artPixel), height / Math.max(1, root.artPixel))
        property variant cover: coverTex
        property variant noise: noiseImage
        fragmentShader: Qt.resolvedUrl("slash.frag.qsb")
    }
}
