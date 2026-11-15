import Quickshell
import QtQuick
import qs.components
import qs.services

PanelPage {
    id: root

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
                        return Theme.icons.bellOff;
                    return NotificationService.unreadCount > 0 ? Theme.icons.bell : Theme.icons.bellOutline;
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
                    glyph: Theme.icons.trash
                    label: "Clear all"
                    onClicked: NotificationService.clearAll()
                }
            }

            Rectangle {
                width: parent.width
                height: 48
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                Icon {
                    id: doNotDisturbIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: NotificationService.doNotDisturb ? Theme.icons.bellOff : Theme.icons.bellOutline
                    color: NotificationService.doNotDisturb ? Theme.text : Theme.secondaryText
                    font.pixelSize: 16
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
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }

                    UiText {
                        width: parent.width
                        text: NotificationService.doNotDisturb ? "Only critical pop-ups" : "All pop-ups"
                        color: Theme.secondaryText
                        font.pixelSize: 10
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
                        text: Theme.icons.bellOutline
                        color: Theme.mutedText
                        font.pixelSize: 32
                    }

                    UiText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "No notifications"
                        color: Theme.secondaryText
                        font.pixelSize: 12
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
                        border.width: 1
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
