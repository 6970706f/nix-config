import QtQuick
import qs.config
import qs.modules.settings

// The keys of one group of Settings' schema (my.shell.settings in home/quickshell/settings.nix).
// It has no list of its own, so a key added there shows up here.
Column {
    id: root

    property string group: "" // in lower case
    property var except: [] // keys the page shows in its own way

    width: parent ? parent.width : 0
    spacing: 9

    Repeater {
        model: Object.keys(Settings.schema).filter(function(key) {
            return Settings.schema[key].group.toLowerCase() === root.group && root.except.indexOf(key) < 0;
        }).sort()

        SettingRow {
            required property string modelData
            key: modelData
        }
    }
}
