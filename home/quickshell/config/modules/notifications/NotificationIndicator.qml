import QtQuick
import qs.components
import qs.services
import qs.style

Item {
    id: root

    readonly property int unreadCount: NotificationService.unreadCount
    property int glyphSize: Tokens.fontDefault
    property int slotSize: 16

    width: root.slotSize
    height: root.slotSize

    Icon {
        anchors.fill: parent
        text: {
            if (NotificationService.doNotDisturb)
                return Icons.bellOff;
            return root.unreadCount > 0 ? Icons.bell : Icons.bellOutline;
        }
        color: root.unreadCount > 0 ? Theme.text : Theme.secondaryText
        font.pixelSize: root.glyphSize
    }

    // unread count, over the bell's top-right corner
    Rectangle {
        x: parent.width - width / 2 - 1
        y: -4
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
