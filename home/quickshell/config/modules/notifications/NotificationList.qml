import Quickshell
import QtQuick
import qs.components
import qs.services

// The notifications kept, newest first, in a list that scrolls.
ListView {
    id: root

    clip: true
    spacing: 8
    boundsBehavior: Flickable.StopAtBounds
    model: ScriptModel {
        objectProp: "key"
        values: NotificationService.history
    }

    delegate: NotificationRow {
        width: ListView.view.width
    }

    EmptyNote {
        visible: root.count === 0
        text: "No notifications"
    }
}
