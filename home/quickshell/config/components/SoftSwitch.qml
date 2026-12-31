import QtQuick
import qs.style

Rectangle {
    id: root

    property bool checked: false

    signal clicked()

    width: 42
    height: 24
    radius: height / 2
    color: root.checked ? Theme.accent : Theme.control
    opacity: root.enabled ? 1 : Tokens.disabledOpacity

    Behavior on color { ColorFade {} }

    Rectangle {
        y: 4
        x: root.checked ? root.width - width - 4 : 4
        width: 16
        height: 16
        radius: 8
        color: root.checked ? Theme.accentText : Theme.secondaryText

        Behavior on x { MoveAnimation {} }
        Behavior on color { ColorFade {} }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        acceptedButtons: Qt.LeftButton
        onClicked: root.clicked()
    }
}
