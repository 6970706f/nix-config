import QtQuick
import qs.style

// An error next to what caused it. Black and white like the rest, so the icon marks it.
Row {
    id: root

    property string text: ""

    width: parent ? parent.width : 0
    visible: root.text.length > 0
    spacing: 6

    Icon {
        id: mark
        text: Icons.error
        font.pixelSize: Tokens.iconSmall
    }

    UiText {
        width: root.width - mark.width - root.spacing
        text: root.text
        textFormat: Text.PlainText
        font.pixelSize: Tokens.fontSmall
        font.weight: Tokens.weightMedium
        wrapMode: Text.Wrap
    }
}
