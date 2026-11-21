import Quickshell
import QtQuick
import QtQuick.Controls
import qs.components
import qs.config
import qs.core
import qs.style

// The settings app: every key of Settings' schema, grouped as Nix declares them
// (my.shell.settings in home/quickshell/settings.nix). It has no list of its own, so a key
// added there shows up here. Structural config (monitors, fonts, apps, palettes) stays in Nix.
FloatingWindow {
    id: window

    // groups in the order their first key appears, keys sorted within a group
    readonly property var groups: {
        const found = [];
        Object.keys(Settings.schema).sort().forEach(function(key) {
            const group = Settings.schema[key].group;
            if (found.indexOf(group) < 0)
                found.push(group);
        });
        return found;
    }
    property string currentGroup: window.groups.length > 0 ? window.groups[0] : ""
    readonly property var currentKeys: Object.keys(Settings.schema).filter(function(key) {
        return Settings.schema[key].group === window.currentGroup;
    }).sort()

    title: "Shell settings"
    implicitWidth: 760
    implicitHeight: 600
    color: Theme.background

    onVisibleChanged: {
        if (!window.visible)
            Windows.settingsOpen = false;
    }

    Shortcut {
        sequence: "Escape"
        onActivated: Windows.settingsOpen = false
    }

    Rectangle {
        width: parent.width
        height: Tokens.accentStrip
        color: Theme.accent
    }

    Column {
        id: top

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 16
        spacing: 12

        PanelHeader {
            width: parent.width
            glyph: Icons.settings
            title: "Shell settings"
            subtitle: Settings.writable
                ? "Saved to " + Host.settingsFile.replace(String(Quickshell.env("HOME") || ""), "~")
                : "Read-only — the settings file needs attention"
        }

        // why the file is read-only, or which saved values were ignored
        Rectangle {
            width: parent.width
            visible: Settings.problems.length > 0
            height: problemText.implicitHeight + 16
            color: "transparent"
            border.width: Tokens.borderWidth
            border.color: Theme.error

            UiText {
                id: problemText
                anchors.fill: parent
                anchors.margins: 8
                text: Settings.problems.join("\n")
                color: Theme.error
                font.pixelSize: Tokens.fontSmall
                wrapMode: Text.Wrap
            }
        }

        SegmentTabs {
            width: parent.width
            tabs: window.groups.map(function(group) { return { key: group, label: group }; })
            current: window.currentGroup
            onPicked: function(key) { window.currentGroup = key; }
        }
    }

    ScrollView {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: top.bottom
        anchors.bottom: parent.bottom
        anchors.margins: 16
        anchors.topMargin: 4
        clip: true

        Column {
            width: window.width - 32

            Repeater {
                model: window.currentKeys

                SettingRow {
                    required property string modelData
                    key: modelData
                }
            }
        }
    }
}
