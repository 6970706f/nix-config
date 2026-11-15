import QtQuick
import qs.components
import qs.services

Item {
    id: root

    readonly property int unreadCount: NotificationService.unreadCount

    width: 24
    height: Theme.tabHeight

    Icon {
        anchors.centerIn: parent
        text: {
            if (NotificationService.doNotDisturb)
                return Theme.icons.bellOff;
            return root.unreadCount > 0 ? Theme.icons.bell : Theme.icons.bellOutline;
        }
        color: root.unreadCount > 0 ? Theme.text : Theme.secondaryText
        font.pixelSize: 13
    }

    Rectangle {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: 2
        visible: root.unreadCount > 0
        width: Math.max(11, badgeLabel.implicitWidth + 4)
        height: 11
        color: Theme.error

        UiText {
            id: badgeLabel
            anchors.centerIn: parent
            text: root.unreadCount > 9 ? "9+" : root.unreadCount
            color: Theme.accentText
            font.pixelSize: 9
        }
    }
}
