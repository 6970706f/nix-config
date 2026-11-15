import QtQuick
import qs.services

Rectangle {
    id: root

    property real value: 0
    property color accent: Theme.accent

    height: 6
    color: Theme.raised

    Rectangle {
        width: parent.width * Math.max(0, Math.min(1, root.value))
        height: parent.height
        color: root.accent
    }
}
