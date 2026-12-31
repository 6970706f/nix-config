import QtQuick
import qs.components
import qs.style

// The NixOS logo on a tile in the theme's own colors: white on black, or the other way round.
Rectangle {
    id: root

    signal clicked()

    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    width: 26
    height: 26
    radius: Tokens.radiusSmall
    color: Theme.background
    scale: mouse.pressed ? 0.92 : 1

    Behavior on scale { FadeAnimation {} }

    NixLogo {
        anchors.centerIn: parent
    }

    MouseArea {
        id: mouse
        cursorShape: Qt.PointingHandCursor
        anchors.fill: parent
        onClicked: root.clicked()
    }
}
