import QtQuick
import qs.style

Rectangle {
    id: root

    property real value: 0

    height: 6
    radius: height / 2
    color: Theme.control

    Rectangle {
        width: Math.max(root.value > 0 ? parent.height : 0, parent.width * Math.max(0, Math.min(1, root.value)))
        height: parent.height
        radius: height / 2
        color: Theme.accent

        Behavior on width { FadeAnimation {} }
    }
}
