import QtQuick
import qs.services
import qs.style

// A kept notification in a list. The X is all there is to click.
Rectangle {
    id: root

    required property var modelData
    readonly property int padding: 12

    width: parent ? parent.width : 0
    height: card.height + root.padding * 2
    radius: 17
    color: Theme.card

    NotificationCard {
        id: card
        x: root.padding
        y: root.padding
        width: parent.width - root.padding * 2
        entry: root.modelData
        bodyLines: 8
        onCloseRequested: NotificationService.dismiss(root.modelData)
    }
}
