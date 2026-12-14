// A line of text drawn from a pixel glyph sheet (art/lock_art.py), each art
// pixel `k` screen pixels and never smoothed, so words sit in the art at the
// same pixel size as everything around them. Characters the sheet lacks are
// drawn as spaces. Plain QtQuick.
import QtQuick

Item {
    id: pt
    property string text: ""
    property url sheet: ""
    property string chars: ""
    property int cellW: 4
    property int cellH: 6
    property int row: 0              // tone: which row of the sheet
    property real k: 2
    readonly property string shown: text.toUpperCase()

    implicitWidth: shown.length * cellW * k
    implicitHeight: cellH * k
    width: implicitWidth
    height: implicitHeight

    Row {
        Repeater {
            model: pt.shown.length
            delegate: Image {
                required property int index
                readonly property int at: Math.max(0, pt.chars.indexOf(pt.shown.charAt(index)))
                width: pt.cellW * pt.k
                height: pt.cellH * pt.k
                source: pt.sheet
                sourceClipRect: Qt.rect(at * pt.cellW, pt.row * pt.cellH, pt.cellW, pt.cellH)
                smooth: false
                mipmap: false
                cache: true
            }
        }
    }
}
