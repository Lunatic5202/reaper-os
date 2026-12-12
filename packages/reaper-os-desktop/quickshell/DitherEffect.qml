// The dither shader as a ready-made layer effect: put it on any item with
// layer.enabled while it comes or goes, and it shows or hides an art pixel at
// a time in the Bayer pattern. Pure QtQuick.
import QtQuick

ShaderEffect {
    property real progress: 1                    // 0 hidden .. 1 shown
    property real cell: 2                        // screen pixels per art pixel
    property size size: Qt.size(width, height)
    property point origin: Qt.point(0, 0)
    property point axis: Qt.point(0, 0.6)        // top first
    fragmentShader: "dither.frag.qsb"
}
