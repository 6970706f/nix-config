import QtQuick

// The padded inside of a panel page; the panel itself draws the background (core/PopupWindow).
Item {
    id: root

    property var window: null
    property int padding: 18
    default property alias content: body.data

    anchors.fill: parent
    focus: root.window ? root.window.visible : false

    Item {
        id: body
        anchors.fill: parent
        anchors.margins: root.padding
    }
}
