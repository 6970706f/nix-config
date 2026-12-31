import Quickshell
import QtQuick
import qs.components
import qs.core
import qs.modules.notifications
import qs.modules.views
import qs.services
import qs.style

// The control center itself: the time, tiles, volume and notifications. A tile's options open
// in a drawer on this same page, one at a time.
SidePage {
    id: root

    // the open drawer: network, silence, display, sound; IPC opens them by this name too
    property string activeTab: ""

    readonly property bool wired: Network.kind === "ethernet"
    readonly property bool wifiTile: Network.wifiAvailable && !root.wired
    readonly property var monitor: Displays.monitor(root.screenName)

    signal pageRequested(string page)

    function toggleDrawer(name) {
        root.activeTab = root.activeTab === name ? "" : name;
    }

    function arrow(name) {
        return root.activeTab === name ? Icons.chevronUp : Icons.chevronDown;
    }

    onVisibleChanged: {
        NotificationService.setCenterOpen(root.visible);
        if (root.visible) {
            SystemMetrics.refreshDetails();
            Brightness.refresh();
            Displays.refresh();
        } else {
            root.activeTab = "";
        }
    }

    // the brightness keys change it with the panel open; sysfs has no change events
    Timer {
        interval: 2000
        running: root.visible && Brightness.available
        repeat: true
        onTriggered: Brightness.refresh()
    }

    Item {
        width: parent.width
        height: 38

        UiText {
            id: time
            anchors.verticalCenter: parent.verticalCenter
            text: Clock.time
            font.pixelSize: Tokens.fontDisplay
            font.weight: Tokens.weightMedium
            font.letterSpacing: -0.3
            font.features: ({ tnum: 1 })
        }

        Column {
            anchors.left: time.right
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter

            UiText {
                text: Clock.shortDate
                font.weight: Tokens.weightMedium
            }

            UiText {
                text: "Up for " + SystemMetrics.formatUptime(SystemMetrics.uptimeSeconds)
                color: Theme.secondaryText
                font.pixelSize: Tokens.fontSmall
            }
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            RoundButton {
                filled: true
                glyph: Icons.wallpaper
                onClicked: Windows.openWallpaper()
            }

            RoundButton {
                filled: true
                glyph: Icons.settings
                onClicked: Windows.openSettings("")
            }

            RoundButton {
                filled: true
                glyph: Icons.power
                onClicked: Windows.openPower("")
            }
        }
    }

    Column {
        id: tiles

        readonly property real tileWidth: (width - 10) / 2

        width: parent.width
        spacing: 10

        Row {
            spacing: 10

            QuickTile {
                width: tiles.tileWidth
                glyph: Network.icon
                title: root.wifiTile ? "Wi-Fi" : "Network"
                detail: Network.summary
                checked: root.wired || (root.wifiTile && Network.wifiEnabled)
                optionsGlyph: root.arrow("network")
                onClicked: {
                    if (root.wifiTile)
                        Network.setWifiEnabled(!Network.wifiEnabled);
                    else
                        root.toggleDrawer("network");
                }
                onOptionsClicked: root.toggleDrawer("network")
            }

            QuickTile {
                width: tiles.tileWidth
                glyph: Theme.dark ? Icons.moon : Icons.sun
                title: "Dark theme"
                detail: Theme.dark ? "On" : "Off"
                checked: Theme.dark
                onClicked: Theme.toggle()
            }
        }

        Drawer {
            open: root.activeTab === "network"
            sourceComponent: NetworkView {
                openColor: Theme.cardHover
            }
        }

        Row {
            spacing: 10

            QuickTile {
                width: tiles.tileWidth
                glyph: Icons.doNotDisturb
                title: "Do not disturb"
                detail: {
                    if (!NotificationService.doNotDisturb)
                        return "Off";
                    return NotificationService.doNotDisturbUntil > 0
                        ? "Until " + Clock.formatTime(new Date(NotificationService.doNotDisturbUntil))
                        : "On";
                }
                checked: NotificationService.doNotDisturb
                optionsGlyph: root.arrow("silence")
                onClicked: NotificationService.doNotDisturb = !NotificationService.doNotDisturb
                onOptionsClicked: root.toggleDrawer("silence")
            }

            QuickTile {
                width: tiles.tileWidth
                glyph: Icons.monitor
                title: "Display"
                detail: root.monitor ? Displays.sizeLabel(root.monitor) : "Unavailable"
                optionsGlyph: root.arrow("display")
                onClicked: root.toggleDrawer("display")
                onOptionsClicked: root.toggleDrawer("display")
            }
        }

        // only on machines that have them
        Row {
            visible: bluetoothTile.visible || batteryTile.visible
            spacing: 10

            QuickTile {
                id: bluetoothTile
                visible: !!BluetoothService.adapter
                width: tiles.tileWidth
                glyph: BluetoothService.enabled ? Icons.bluetooth : Icons.bluetoothOff
                title: "Bluetooth"
                detail: {
                    const connected = BluetoothService.connectedDevices;
                    if (!BluetoothService.enabled)
                        return "Off";
                    if (connected.length === 0)
                        return "On";
                    return connected.length === 1 ? BluetoothService.deviceName(connected[0]) : connected.length + " devices";
                }
                checked: BluetoothService.enabled
                optionsGlyph: Icons.chevronRight
                onClicked: BluetoothService.togglePower()
                onOptionsClicked: root.pageRequested("bluetooth")
            }

            QuickTile {
                id: batteryTile
                visible: Battery.available
                width: tiles.tileWidth
                glyph: Battery.icon
                title: "Battery"
                detail: Battery.percent + "%, " + Battery.status.toLowerCase()
                optionsGlyph: Icons.chevronRight
                onClicked: root.pageRequested("battery")
                onOptionsClicked: root.pageRequested("battery")
            }
        }
    }

    Drawer {
        open: root.activeTab === "silence"
        sourceComponent: ListRow {
            clickable: false
            highlight: false
            glyph: Icons.schedule
            title: "Silence for"

            Segmented {
                allRaised: true
                options: [
                    { key: 1, label: "1 h" },
                    { key: 2, label: "2 h" },
                    { key: 8, label: "8 h" }
                ]
                onPicked: function(hours) {
                    NotificationService.silenceFor(hours);
                    root.activeTab = "";
                }
            }
        }
    }

    Drawer {
        open: root.activeTab === "display"
        sourceComponent: ModeList {
            monitorName: root.screenName
        }
    }

    Column {
        width: parent.width
        spacing: 6

        SliderRow {
            glyph: AudioStatus.volumeIcon
            ready: AudioStatus.hasSink
            muted: AudioStatus.muted
            level: AudioStatus.volume
            onMuteToggled: AudioStatus.toggleMute()
            onLevelMoved: function(level) { AudioStatus.setVolume(level); }

            RoundButton {
                glyph: root.arrow("sound")
                onClicked: root.toggleDrawer("sound")
            }
        }

        SliderRow {
            visible: Brightness.available
            glyph: Icons.sun
            toggleable: false
            level: Brightness.level
            onLevelMoved: function(level) { Brightness.setLevel(level); }

            // keeps both sliders the same length
            Item {
                width: 30
                height: 30
            }
        }
    }

    Drawer {
        open: root.activeTab === "sound"
        sourceComponent: Column {
            SectionTitle {
                text: "Output"
            }

            DeviceList {}

            Separator {}

            SectionTitle {
                text: "Apps"
            }

            StreamList {}
        }
    }

    Column {
        width: parent.width

        SectionTitle {
            text: "Notifications"

            SoftButton {
                visible: NotificationService.history.length > 0
                implicitHeight: 28
                fontSize: Tokens.fontSmall
                glyph: Icons.clearAll
                label: "Clear all"
                onClicked: NotificationService.clearAll()
            }
        }

        EmptyNote {
            visible: NotificationService.history.length === 0
            text: "No notifications"
        }

        Column {
            width: parent.width
            topPadding: 6
            spacing: 8

            Repeater {
                model: ScriptModel {
                    objectProp: "key"
                    values: NotificationService.history
                }

                delegate: NotificationRow {}
            }
        }
    }
}
