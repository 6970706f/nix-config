import QtQuick
import QtQuick.Effects
import qs.style

// A surface that floats on its own over the windows, with its shadow: the launcher's and the
// clipboard's fields and lists.
Rectangle {
    id: root

    color: Theme.background

    RectangularShadow {
        anchors.fill: parent
        z: -1
        radius: root.radius
        blur: 40
        offset.y: 12
        color: Theme.shadow
    }

    // swallows clicks on the surface so they don't reach the close area
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    }
}
