import QtQuick
import qs.style

// The heading of a group inside a panel, with room for a button on its right.
Item {
    id: root

    property string text: ""
    default property alias trailing: trailingRow.data

    width: parent ? parent.width : 0
    implicitHeight: 30
    height: implicitHeight

    UiText {
        x: 4
        anchors.verticalCenter: parent.verticalCenter
        text: root.text
        font.weight: Tokens.weightMedium
    }

    Row {
        id: trailingRow
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
    }
}
