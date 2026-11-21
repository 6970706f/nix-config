import QtQuick
import qs.style

Item {
    id: root

    property var window: null
    property color accent: Theme.accent
    property int padding: 16

    default property alias content: body.data

    anchors.fill: parent
    focus: root.window ? root.window.visible : false

    Rectangle {
        anchors.fill: parent
        color: Theme.background
        border.width: Tokens.borderWidth
        border.color: Theme.border
    }

    Rectangle {
        width: parent.width
        height: Tokens.accentStrip
        color: root.accent
    }

    Item {
        id: body
        anchors.fill: parent
        anchors.margins: root.padding
    }
}
