import QtQuick
import qs.style

// What a list says when it has nothing to show.
UiText {
    width: parent ? parent.width : 0
    topPadding: 22
    bottomPadding: 22
    horizontalAlignment: Text.AlignHCenter
    wrapMode: Text.Wrap
    color: Theme.secondaryText
    font.pixelSize: Tokens.fontBody
}
