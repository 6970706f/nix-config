import QtQuick
import qs.services

Rectangle {
    id: root

    property bool checked: false
    property color accent: Theme.accent

    signal clicked()

    width: 36
    height: 18
    color: root.checked ? root.accent : "transparent"
    border.width: 1
    border.color: root.checked ? root.accent : Theme.mutedText
    opacity: root.enabled ? 1 : 0.45

    Rectangle {
        y: 3
        x: root.checked ? root.width - width - 3 : 3
        width: 12
        height: 12
        color: root.checked ? Theme.accentText : Theme.secondaryText
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        acceptedButtons: Qt.LeftButton
        onClicked: root.clicked()
    }
}
