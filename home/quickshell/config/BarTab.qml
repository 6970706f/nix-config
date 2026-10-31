import QtQuick

// A segment of the bar, set off from its neighbours by hairlines.
Item {
    id: root

    default property alias content: contentRow.data
    property alias spacing: contentRow.spacing
    property int sidePadding: 1
    property bool leftEdge: false
    property bool rightEdge: false

    implicitWidth: Math.ceil(contentRow.implicitWidth) + root.sidePadding * 2
    width: implicitWidth
    height: Theme.tabHeight

    Rectangle {
        visible: root.leftEdge
        width: 1
        height: parent.height
        color: Theme.stroke
    }

    Rectangle {
        visible: root.rightEdge
        x: parent.width - 1
        width: 1
        height: parent.height
        color: Theme.stroke
    }

    Row {
        id: contentRow
        x: root.sidePadding
        y: Math.round((root.height - height) / 2)
        spacing: 0
    }
}
