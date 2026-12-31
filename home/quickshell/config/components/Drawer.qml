import QtQuick
import qs.style

// Options that drop in below what they belong to. The content only exists while it's open, so
// it starts fresh every time.
Rectangle {
    id: root

    property bool open: false
    property alias sourceComponent: loader.sourceComponent
    readonly property int padding: 8

    property real progress: root.open ? 1 : 0
    Behavior on progress { MoveAnimation {} }

    width: parent ? parent.width : 0
    implicitHeight: loader.height + root.padding * 2
    height: implicitHeight
    visible: root.open
    opacity: root.progress
    transform: Translate { y: -10 * (1 - root.progress) }
    radius: Tokens.radiusTile
    color: Theme.card

    Loader {
        id: loader
        x: root.padding
        y: root.padding
        width: root.width - root.padding * 2
        active: root.open
    }
}
