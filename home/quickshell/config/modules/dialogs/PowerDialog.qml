import QtQuick
import qs.components
import qs.core
import qs.services

// Asks before ending or pausing the session. Hibernating and logging out are only offered when
// the dialog was opened for them, from the launcher.
DialogWindow {
    id: root

    readonly property string key: Windows.powerAction
    readonly property var action: Session.action(root.key)

    screen: Screens.focusedScreen
    glyph: root.action.icon
    title: root.action.question
    message: root.action.details
    acceptLabel: root.action.label
    busy: Session.busy

    onCancelled: Windows.closePower()
    onAccepted: Session.run(root.key)

    Connections {
        target: Session

        // what fails is explained here; what works either ends the session or pauses it
        function onFinished(ok) {
            if (ok)
                Windows.closePower();
        }
    }

    Item {
        width: 1
        height: 2
    }

    Segmented {
        width: parent.width
        stretched: true
        current: root.key
        options: Session.actions.filter(function(action) {
            return ["shutdown", "reboot", "suspend"].indexOf(action.key) >= 0 || action.key === root.offered;
        })
        onPicked: function(key) { Windows.powerAction = key; }
    }

    Binding {
        target: Windows
        property: "powerFocus"
        value: root.focusedAnswer
    }

    // the action it was opened with stays among the options
    property string offered: ""
    Component.onCompleted: root.offered = root.key

    ErrorNote {
        text: Session.error
    }
}
