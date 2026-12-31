import QtQuick
import qs.style

// A checkbox and its label.
Item {
    id: root

    property string label: ""
    property bool checked: false

    signal clicked()

    implicitWidth: box.width + 9 + text.implicitWidth
    implicitHeight: 20

    Rectangle {
        id: box
        anchors.verticalCenter: parent.verticalCenter
        width: 18
        height: 18
        radius: 6
        color: root.checked ? Theme.accent : "transparent"
        border.width: 2
        border.color: root.checked ? Theme.accent : Theme.secondaryText

        Icon {
            anchors.centerIn: parent
            visible: root.checked
            text: Icons.check
            color: Theme.accentText
            font.pixelSize: 14
        }
    }

    UiText {
        id: text
        anchors.left: box.right
        anchors.leftMargin: 9
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        font.pixelSize: Tokens.fontBody
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
