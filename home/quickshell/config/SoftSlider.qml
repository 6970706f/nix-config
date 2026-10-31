import QtQuick
import QtQuick.Controls

// Thin flat track with a square handle.
Slider {
    id: control

    property color accent: Theme.iris

    readonly property real handleCenter: control.visualPosition * control.availableWidth

    height: 26
    padding: 0
    leftPadding: 0
    rightPadding: 0
    topPadding: 0
    bottomPadding: 0
    opacity: control.enabled ? 1 : 0.45

    background: Item {
        x: control.leftPadding
        y: control.topPadding + (control.availableHeight - height) / 2
        width: control.availableWidth
        height: 4

        Rectangle {
            anchors.fill: parent
            color: Theme.raised
        }

        Rectangle {
            width: Math.max(0, control.handleCenter)
            height: parent.height
            color: control.accent
        }
    }

    handle: Rectangle {
        x: control.leftPadding + control.handleCenter - width / 2
        y: control.topPadding + (control.availableHeight - height) / 2
        width: 6
        height: 16
        color: control.pressed || control.hovered ? Theme.text : Theme.subtle
    }
}
