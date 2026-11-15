import QtQuick
import qs.components
import qs.services

Item {
    id: root

    property string glyph: ""
    property color accent: Theme.accent
    property bool active: true

    signal clicked()

    width: 30
    height: Theme.tabHeight

    Rectangle {
        anchors.fill: parent
        color: mouse.containsMouse ? Theme.hover : "transparent"
    }

    Icon {
        anchors.centerIn: parent
        text: root.glyph
        color: mouse.containsMouse ? root.accent : (root.active ? Theme.secondaryText : Theme.mutedText)
        font.pixelSize: 13
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton
        onClicked: root.clicked()
    }
}
