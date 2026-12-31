import Quickshell
import QtQuick
import qs.components
import qs.services
import qs.style

// The notifications kept, newest first. The X on each is all there is to click.
ListView {
    id: root

    readonly property int cardPadding: 12

    clip: true
    spacing: 8
    boundsBehavior: Flickable.StopAtBounds
    model: ScriptModel {
        objectProp: "key"
        values: NotificationService.history
    }

    delegate: Rectangle {
        id: row

        required property var modelData

        width: ListView.view.width
        height: card.height + root.cardPadding * 2
        radius: 17
        color: Theme.card

        NotificationCard {
            id: card
            x: root.cardPadding
            y: root.cardPadding
            width: parent.width - root.cardPadding * 2
            entry: row.modelData
            bodyLines: 8
            onCloseRequested: NotificationService.dismiss(row.modelData)
        }
    }

    EmptyNote {
        visible: root.count === 0
        text: "No notifications"
    }
}
