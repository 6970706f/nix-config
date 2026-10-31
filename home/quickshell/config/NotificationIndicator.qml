import QtQuick

// Bar button for the notification center, with a badge counting what is still unread.
Item {
    id: root

    readonly property int unreadCount: NotificationService.unreadCount

    signal clicked()

    width: button.width
    height: button.height

    BarIconButton {
        id: button
        active: NotificationService.history.length > 0
        glyph: {
            if (NotificationService.doNotDisturb)
                return Theme.icons.bellOff;
            return root.unreadCount > 0 ? Theme.icons.bell : Theme.icons.bellOutline;
        }
        onClicked: root.clicked()
    }

    Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: 2
        anchors.top: parent.top
        anchors.topMargin: 2
        visible: root.unreadCount > 0
        width: Math.max(11, badgeLabel.implicitWidth + 4)
        height: 11
        color: Theme.love

        UiText {
            id: badgeLabel
            anchors.centerIn: parent
            text: root.unreadCount > 9 ? "9+" : root.unreadCount
            color: Theme.onAccent
            font.pixelSize: 9
        }
    }
}
