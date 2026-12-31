import QtQuick
import qs.style

// A glyph from Icons. Native rendering is on purpose: the other two leave seams inside filled
// glyphs, whose outlines overlap.
Text {
    property bool filled: false

    color: Theme.text
    font.family: Theme.iconFont
    font.pixelSize: Tokens.iconSize
    font.variableAxes: ({ FILL: filled ? 1 : 0 })
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering
}
