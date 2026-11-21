import QtQuick
import qs.components
import qs.style

Item {
    id: root

    signal clicked()

    width: 33
    height: Tokens.tabHeight

    Rectangle {
        anchors.fill: parent
        color: mouse.containsMouse ? Theme.hover : "transparent"
    }

    Icon {
        anchors.centerIn: parent
        text: Icons.nix
        font.pixelSize: Tokens.fontLarge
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
