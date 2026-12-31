import QtQuick
import qs.style

Item {
    id: root

    property var window: null
    property int padding: 16

    default property alias content: body.data

    anchors.fill: parent
    focus: root.window ? root.window.visible : false

    Rectangle {
        anchors.fill: parent
        radius: Tokens.radiusPanel
        color: Theme.background
    }

    Item {
        id: body
        anchors.fill: parent
        anchors.margins: root.padding
    }
}
