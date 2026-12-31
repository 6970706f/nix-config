import QtQuick
import qs.components

// A side panel page: a column as tall as its content, that scrolls once the screen ends.
PanelPage {
    id: root

    property string screenName: ""
    readonly property int padding: 18
    default property alias content: column.data

    implicitHeight: column.implicitHeight + root.padding * 2

    Flickable {
        anchors.fill: parent
        contentHeight: root.implicitHeight
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: column
            x: root.padding
            y: root.padding
            width: parent.width - root.padding * 2
            spacing: 14
        }
    }
}
