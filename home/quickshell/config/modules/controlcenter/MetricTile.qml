import QtQuick
import qs.components
import qs.style

Rectangle {
    id: root

    property string glyph: ""
    property string label: ""
    property string value: ""
    property real level: 0
    property color accent: Theme.accent

    signal clicked()

    height: 66
    color: mouse.containsMouse ? Theme.raised : Theme.surface

    Row {
        x: 10
        y: 9
        spacing: 5

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            text: root.glyph
            color: Theme.secondaryText
            font.pixelSize: Tokens.fontBody
        }

        UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            color: Theme.secondaryText
            font.pixelSize: Tokens.fontCaption
        }
    }

    UiText {
        x: 10
        y: 27
        text: root.value
        font.pixelSize: Tokens.fontLarge
    }

    MeterBar {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 10
        height: 3
        value: root.level
        accent: root.accent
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
