import QtQuick
import qs.services

Item {
    id: root

    property string glyph: ""
    property color accent: Theme.iris
    property string title: ""
    property string subtitle: ""

    default property alias trailing: trailingRow.data

    width: parent ? parent.width : 0
    height: 40

    Icon {
        id: badge
        anchors.verticalCenter: parent.verticalCenter
        width: 22
        text: root.glyph
        color: root.accent
        font.pixelSize: 18
    }

    Column {
        anchors.left: badge.right
        anchors.leftMargin: 10
        anchors.right: trailingRow.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        UiText {
            width: parent.width
            text: root.title
            font.pixelSize: 14
            elide: Text.ElideRight
        }

        UiText {
            width: parent.width
            visible: text.length > 0
            text: root.subtitle
            color: Theme.subtle
            font.pixelSize: 11
            elide: Text.ElideRight
        }
    }

    Row {
        id: trailingRow
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
    }
}
