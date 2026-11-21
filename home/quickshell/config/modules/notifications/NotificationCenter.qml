import Quickshell
import QtQuick
import qs.components
import qs.services
import qs.style

PanelPage {
    id: root

    readonly property int emptyGlyphSize: 32

    readonly property int listHeight: NotificationService.history.length > 0
        ? Math.max(1, Math.min(notificationList.contentHeight, 520))
        : 132

    implicitHeight: 40 + 14 + 48 + 14 + root.listHeight + 32

    onVisibleChanged: NotificationService.setCenterOpen(root.visible)

    Connections {
        target: NotificationService

        function onActionInvoked() {
            if (root.visible)
                root.closeRequested();
        }
    }

    PanelSurface {
        window: root

        Column {
            anchors.fill: parent
            spacing: 14

            PanelHeader {
                showBack: true
                onBackClicked: root.backRequested()
                glyph: {
                    if (NotificationService.doNotDisturb)
                        return Icons.bellOff;
                    return NotificationService.unreadCount > 0 ? Icons.bell : Icons.bellOutline;
                }
                title: "Notifications"
                subtitle: {
                    if (NotificationService.unreadCount > 0)
                        return NotificationService.unreadCount + " unread";
                    const total = NotificationService.history.length;
                    if (total === 0)
                        return "You're all caught up";
                    return total === 1 ? "1 notification" : total + " notifications";
                }

                SoftButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: NotificationService.history.length > 0
                    variant: "ghost"
                    glyph: Icons.trash
                    label: "Clear all"
                    onClicked: NotificationService.clearAll()
                }
            }

            Rectangle {
                width: parent.width
                height: 48
                color: Theme.surface
                border.width: Tokens.borderWidth
                border.color: Theme.border

                Icon {
                    id: doNotDisturbIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: NotificationService.doNotDisturb ? Icons.bellOff : Icons.bellOutline
                    color: NotificationService.doNotDisturb ? Theme.text : Theme.secondaryText
                    font.pixelSize: Tokens.fontXLarge
                }

                Column {
                    anchors.left: doNotDisturbIcon.right
                    anchors.leftMargin: 10
                    anchors.right: doNotDisturbSwitch.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    UiText {
                        width: parent.width
                        text: "Do not disturb"
                        font.pixelSize: Tokens.fontBody
                        elide: Text.ElideRight
                    }

                    UiText {
                        width: parent.width
                        text: NotificationService.doNotDisturb ? "Only critical pop-ups" : "All pop-ups"
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontCaption
                        elide: Text.ElideRight
                    }
                }

                SoftSwitch {
                    id: doNotDisturbSwitch
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    checked: NotificationService.doNotDisturb
                    onClicked: NotificationService.doNotDisturb = !NotificationService.doNotDisturb
                }
            }

            Item {
                width: parent.width
                height: root.listHeight

                Column {
                    anchors.centerIn: parent
                    visible: NotificationService.history.length === 0
                    spacing: 8

                    Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Icons.bellOutline
                        color: Theme.mutedText
                        font.pixelSize: root.emptyGlyphSize
                    }

                    UiText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "No notifications"
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontBody
                    }
                }

                ListView {
                    id: notificationList
                    anchors.fill: parent
                    clip: true
                    spacing: 6
                    boundsBehavior: Flickable.StopAtBounds
                    model: ScriptModel {
                        objectProp: "key"
                        values: NotificationService.history
                    }

                    delegate: Rectangle {
                        id: notificationRow

                        required property var modelData

                        width: notificationList.width
                        height: rowCard.height + 20
                        color: rowCard.hovered ? Theme.hover : Theme.surface
                        border.width: Tokens.borderWidth
                        border.color: modelData.critical ? Theme.error : Theme.border

                        NotificationCard {
                            id: rowCard
                            x: 10
                            y: 10
                            width: parent.width - 20
                            entry: notificationRow.modelData
                            showUnread: true
                            expandable: true
                            onCloseRequested: NotificationService.dismiss(notificationRow.modelData)
                        }
                    }
                }
            }
        }
    }
}
