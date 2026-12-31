import QtQuick
import QtQuick.Controls
import qs.style

Slider {
    id: control

    readonly property int trackHeight: 6
    readonly property int handleSize: 15

    implicitWidth: 120
    implicitHeight: 24
    padding: 0
    from: 0
    to: 1
    stepSize: 0.01
    opacity: control.enabled ? 1 : Tokens.disabledOpacity

    background: Item {
        y: (control.height - height) / 2
        width: control.width
        height: control.trackHeight

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: Theme.control
        }

        Rectangle {
            width: control.handle.x + control.handleSize / 2
            height: parent.height
            radius: height / 2
            color: Theme.accent
        }
    }

    handle: Rectangle {
        x: control.visualPosition * (control.width - width)
        y: (control.height - height) / 2
        width: control.handleSize
        height: control.handleSize
        radius: width / 2
        color: Theme.accent
        scale: control.pressed || control.hovered ? 1.2 : 1

        Behavior on scale { FadeAnimation {} }
    }

    HoverHandler {
        cursorShape: Qt.PointingHandCursor
    }
}
