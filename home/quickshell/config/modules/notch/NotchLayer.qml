import QtQuick
import qs.components

// What the notch shows in one of its modes (or several, separated by spaces), centered in the
// shape so it holds still while the shape grows around it.
Item {
    id: root

    required property string mode
    required property string shownIn

    readonly property bool current: root.shownIn.split(" ").indexOf(root.mode) >= 0

    anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined
    enabled: root.current
    visible: opacity > 0
    opacity: root.current ? 1 : 0

    Behavior on opacity { FadeAnimation {} }
}
