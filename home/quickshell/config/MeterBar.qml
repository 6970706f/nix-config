import QtQuick

Rectangle {
    id: root

    // Fill fraction between 0 and 1.
    property real value: 0
    property color accent: Theme.iris

    height: 6
    color: Theme.raised

    Rectangle {
        width: parent.width * Math.max(0, Math.min(1, root.value))
        height: parent.height
        color: root.accent
    }
}
