import QtQuick
import qs.components
import qs.services

Item {
    id: root

    property string glyph: ""
    property color accent: Theme.iris
    property bool active: true

    signal clicked()

    width: 30
    height: Theme.tabHeight

    Rectangle {
        anchors.fill: parent
        color: mouse.containsMouse ? Theme.raised : "transparent"
    }

    Icon {
        anchors.centerIn: parent
        text: root.glyph
        color: mouse.containsMouse ? root.accent : (root.active ? Theme.subtle : Theme.muted)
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
