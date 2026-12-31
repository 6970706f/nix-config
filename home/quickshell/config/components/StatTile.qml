import QtQuick
import qs.style

Rectangle {
    id: root

    property string label: ""
    property string value: ""

    height: 58
    radius: Tokens.radiusRow
    color: Theme.card

    Column {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 14
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        UiText {
            width: parent.width
            text: root.value
            font.weight: Tokens.weightMedium
            elide: Text.ElideRight
        }

        UiText {
            width: parent.width
            text: root.label
            color: Theme.secondaryText
            font.pixelSize: Tokens.fontSmall
            elide: Text.ElideRight
        }
    }
}
