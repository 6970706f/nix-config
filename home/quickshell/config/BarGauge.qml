import QtQuick

// Icon and percentage. The value only takes on color once it is worth noticing.
Item {
    id: root

    property string glyph: ""
    property int percent: 0
    property color accent: Theme.subtle

    signal clicked()

    width: 55
    height: Theme.tabHeight

    Rectangle {
        anchors.fill: parent
        color: mouse.containsMouse ? Theme.raised : "transparent"
    }

    Icon {
        id: icon
        x: 8
        anchors.verticalCenter: parent.verticalCenter
        width: 12
        text: root.glyph
        color: Theme.levelColor(root.percent, root.accent)
        font.pixelSize: 13
    }

    UiText {
        anchors.left: icon.right
        anchors.leftMargin: 5
        anchors.verticalCenter: parent.verticalCenter
        text: root.percent + "%"
        color: Theme.levelColor(root.percent, Theme.text)
        font.pixelSize: 12
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton
        onClicked: root.clicked()
    }
}
