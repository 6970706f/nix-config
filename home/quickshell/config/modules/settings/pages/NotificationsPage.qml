import Quickshell
import QtQuick
import qs.components
import qs.config
import qs.modules.settings
import qs.services
import qs.style

Column {
    id: root

    width: parent ? parent.width : 0
    spacing: 9

    property string error: ""

    // shows the choice at once, with a notification that takes the same way as any other
    function choose(key, value) {
        root.error = Settings.set(key, value);
        if (root.error.length === 0)
            root.sendSample();
    }

    function sendSample() {
        Quickshell.execDetached([Quickshell.shellPath("scripts/notify-send"), "--app-name", "Shell settings",
            "--icon", "preferences-system", "Sample notification", "This is how they look."]);
    }

    SettingCard {
        glyph: Icons.doNotDisturb
        title: "Do not disturb"
        subtitle: "Notifications go straight to the control center and stay off the screen"

        SoftSwitch {
            checked: NotificationService.doNotDisturb
            onClicked: NotificationService.doNotDisturb = !NotificationService.doNotDisturb
        }
    }

    SettingCard {
        glyph: Icons.desktop
        title: "Where they show"
        error: root.error

        Segmented {
            options: [{ key: "notch", label: "In the notch" }, { key: "corner", label: "In the corner" }]
            current: Settings.values["notifications.position"]
            onPicked: function(value) { root.choose("notifications.position", value); }
        }
    }

    SettingCard {
        glyph: Icons.timer
        title: "Time on screen"
        subtitle: "Hovering pauses the countdown"

        Segmented {
            options: Settings.schema["notifications.duration"].choices.map(function(seconds) {
                return { key: seconds, label: seconds + " s" };
            })
            current: Settings.values["notifications.duration"]
            onPicked: function(value) { root.choose("notifications.duration", value); }
        }
    }

    SettingCard {
        glyph: Icons.chat
        title: "Test"
        subtitle: "Sends a sample notification"

        SoftButton {
            label: "Send"
            onClicked: root.sendSample()
        }
    }

    SchemaPage {
        group: "notifications"
        except: ["notifications.position", "notifications.duration"]
    }
}
