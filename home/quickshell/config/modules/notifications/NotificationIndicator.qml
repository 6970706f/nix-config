import QtQuick
import qs.components
import qs.services
import qs.style

Item {
    id: root

    readonly property int unreadCount: NotificationService.unreadCount

    width: 24
    height: Tokens.tabHeight

    Icon {
        anchors.centerIn: parent
        text: {
            if (NotificationService.doNotDisturb)
                return Icons.bellOff;
            return root.unreadCount > 0 ? Icons.bell : Icons.bellOutline;
        }
        color: root.unreadCount > 0 ? Theme.text : Theme.secondaryText
        font.pixelSize: Tokens.fontDefault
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
            font.pixelSize: Tokens.fontTiny
        }
    }
}
