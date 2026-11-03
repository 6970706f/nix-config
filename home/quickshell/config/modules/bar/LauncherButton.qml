import QtQuick
import qs.components
import qs.services

Item {
    id: root

    signal clicked()

    width: 33
    height: Theme.tabHeight

    Rectangle {
        anchors.fill: parent
        color: mouse.containsMouse ? Theme.raised : "transparent"
    }

    Icon {
        anchors.centerIn: parent
        text: Theme.icons.nix
        font.pixelSize: 15
    }

    MouseArea {
        id: mouse
        cursorShape: Qt.PointingHandCursor
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        onClicked: root.clicked()
    }
}
