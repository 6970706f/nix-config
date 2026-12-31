import Quickshell.Widgets
import QtQuick
import qs.components
import qs.config
import qs.core
import qs.modules.settings
import qs.services
import qs.style

// Resolution, refresh rate and scale of a monitor. Nothing changes until "Apply", which asks
// whether to keep the result (modules/dialogs/DisplayDialog).
Column {
    id: root

    property string monitorName: Screens.focusedName
    readonly property var monitor: Displays.monitor(root.monitorName)
    // what was chosen and not applied yet
    property var draft: ({})
    readonly property var wanted: root.monitor ? Displays.complete(root.monitor, root.draft) : null
    readonly property bool changed: !!root.wanted && !Displays.sameMode(root.wanted, root.monitor)
    property string error: ""

    width: parent ? parent.width : 0
    spacing: 9

    Component.onCompleted: Displays.refresh()
    onMonitorNameChanged: root.draft = ({})

    function choose(next) {
        root.error = "";
        root.draft = Object.assign({}, root.draft, next);
    }

    Connections {
        target: Displays

        // it's the monitor's own now, or it will go back
        function onPendingChanged() {
            if (Displays.pending)
                root.draft = ({});
        }
    }

    EmptyNote {
        visible: !root.monitor
        text: "Hyprland didn't list any monitor"
    }

    Segmented {
        visible: Displays.monitors.length > 1
        options: Displays.monitors.map(function(monitor) { return { key: monitor.name, label: monitor.name }; })
        current: root.monitor ? root.monitor.name : ""
        onPicked: function(name) { root.monitorName = name; }
    }

    Rectangle {
        width: parent.width
        height: 236
        radius: Tokens.radiusCard
        color: Theme.card
        visible: !!root.monitor

        // the bezel
        Rectangle {
            anchors.centerIn: parent
            width: picture.width + 12
            height: picture.height + 12
            radius: 18
            color: Theme.background
            border.width: 2
            border.color: Theme.control
        }

        ClippingRectangle {
            id: picture

            readonly property real ratio: root.wanted ? root.wanted.width / root.wanted.height : 16 / 9

            anchors.centerIn: parent
            height: Math.min(188, parent.width * 0.92 / ratio)
            width: height * ratio
            radius: Tokens.radiusField
            color: Theme.control

            Behavior on width { MoveAnimation {} }

            Image {
                id: wallpaper
                anchors.fill: parent
                source: Wallpapers.url(root.monitor ? Wallpapers.current[root.monitor.name] || "" : "")
                sourceSize.height: 376
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }

            // the text has to be read over any wallpaper
            Rectangle {
                anchors.fill: parent
                visible: wallpaper.status === Image.Ready
                color: Qt.rgba(0, 0, 0, 0.35)
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 60
                height: 9
                bottomLeftRadius: 6
                bottomRightRadius: 6
                color: Theme.background
            }

            Column {
                anchors.centerIn: parent

                UiText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.wanted ? Displays.sizeLabel(root.wanted) : ""
                    color: wallpaper.status === Image.Ready ? Theme.wallpaperText : Theme.text
                    font.pixelSize: Tokens.fontHeadline
                    font.weight: Tokens.weightStrong
                }

                UiText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.monitor ? root.monitor.name : ""
                    color: wallpaper.status === Image.Ready ? Theme.wallpaperText : Theme.text
                }
            }
        }
    }

    SettingCard {
        visible: !!root.monitor
        glyph: Icons.resolution
        title: "Resolution"

        Dropdown {
            options: root.monitor ? root.monitor.modes.map(function(mode, index) {
                return {
                    key: Displays.sizeLabel(mode),
                    label: Displays.sizeLabel(mode),
                    details: index === 0 ? "Recommended" : Displays.aspectLabel(mode)
                };
            }) : []
            current: root.wanted ? Displays.sizeLabel(root.wanted) : ""
            onPicked: function(size) {
                const mode = root.monitor.modes.find(function(mode) { return Displays.sizeLabel(mode) === size; });
                root.choose({ width: mode.width, height: mode.height });
            }
        }
    }

    SettingCard {
        visible: !!root.monitor
        glyph: Icons.refresh
        title: "Refresh rate"

        Dropdown {
            options: root.wanted ? Displays.rates(root.monitor, root.wanted.width, root.wanted.height).map(function(rate) {
                return { key: Math.round(rate), label: Math.round(rate) + " Hz", rate: rate };
            }) : []
            current: root.wanted ? Math.round(root.wanted.refresh) : 0
            onPicked: function(key) {
                root.choose({ refresh: options.find(function(option) { return option.key === key; }).rate });
            }
        }
    }

    SettingCard {
        visible: !!root.monitor
        glyph: Icons.desktop
        title: "Scale"
        subtitle: "Size of text and windows"

        Segmented {
            options: {
                if (!root.wanted)
                    return [];
                // the one in use can be one that isn't offered
                const scales = Displays.scales(root.wanted.width, root.wanted.height);
                if (scales.indexOf(root.wanted.scale) < 0)
                    scales.push(root.wanted.scale);
                return scales.sort(function(a, b) { return a - b; }).map(function(scale) {
                    return { key: scale, label: Math.round(scale * 100) + "%" };
                });
            }
            current: root.wanted ? root.wanted.scale : 1
            onPicked: function(scale) { root.choose({ scale: scale }); }
        }
    }

    ErrorNote {
        x: 18
        width: parent.width - 36
        text: root.error || Displays.error
    }

    Rectangle {
        width: parent.width
        height: 54
        radius: Tokens.radiusCard
        color: Theme.control
        visible: root.changed

        UiText {
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            text: "Changes not applied"
            font.weight: Tokens.weightMedium
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            SoftButton {
                label: "Discard"
                restColor: Theme.card
                onClicked: root.draft = ({})
            }

            SoftButton {
                label: "Apply"
                variant: "accent"
                enabled: !Displays.busy && !Displays.pending
                onClicked: root.error = Displays.apply(root.monitor.name, root.wanted)
            }
        }
    }

    SettingCard {
        glyph: Icons.schedule
        title: "Only for this session"
        subtitle: "To make a change permanent, set it in " + Host.hostFile + " (my.monitors) and rebuild the system."

        SoftButton {
            label: "Restore configured"
            enabled: !Displays.busy && !Displays.pending
            onClicked: Displays.reset()
        }
    }
}
