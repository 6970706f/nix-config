import QtQuick

// The card every popup is drawn on: flat fill, hairline border and an accent rule on top.
Item {
    id: root

    property var window: null
    property color accent: Theme.iris
    property int padding: 16

    default property alias content: body.data

    anchors.fill: parent
    focus: root.window ? root.window.visible : false

    Rectangle {
        anchors.fill: parent
        color: Theme.base
        border.width: 1
        border.color: Theme.stroke
    }

    Rectangle {
        width: parent.width
        height: 2
        color: root.accent
    }

    Item {
        id: body
        anchors.fill: parent
        anchors.margins: root.padding
    }
}
