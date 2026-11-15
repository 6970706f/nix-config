import QtQuick
import qs.services

Rectangle {
    id: root

    property string label: ""
    property string value: ""

    height: 58
    color: Theme.surface
    border.width: 1
    border.color: Theme.border

    Column {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 12
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        UiText {
            width: parent.width
            text: root.value
            font.pixelSize: 15
            elide: Text.ElideRight
        }

        UiText {
            width: parent.width
            text: root.label
            color: Theme.secondaryText
            font.pixelSize: 10
            elide: Text.ElideRight
        }
    }
}
