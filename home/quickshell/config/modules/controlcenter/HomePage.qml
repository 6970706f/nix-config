import QtQuick
import qs.components
import qs.services
import qs.style

PanelPage {
    id: root

    readonly property bool onEthernet: Network.kind === "ethernet"
    readonly property bool wifiTile: !root.onEthernet && Network.wifiAvailable

    readonly property var recentNotifications: NotificationService.history.slice(0, 3)

    signal pageRequested(string page, string argument)

    implicitHeight: content.implicitHeight + surface.padding * 2

    component SectionLabel: UiText {
        height: 16
        color: Theme.secondaryText
        font.pixelSize: Tokens.fontSmall
    }

    Timer {
        interval: 5000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: SystemMetrics.refreshDetails()
    }

    // the brightness keys change it with the panel open; sysfs has no change events
    Timer {
        interval: 2000
        running: root.visible && Brightness.available
        repeat: true
        onTriggered: Brightness.refresh()
    }

    onVisibleChanged: {
        if (root.visible)
            Brightness.refresh();
    }

    PanelSurface {
        id: surface
        window: root

        Column {
            id: content
            width: parent.width
            spacing: 14

            PanelHeader {
                glyph: Icons.nix
                title: "Control center"
                subtitle: "Up " + SystemMetrics.formatUptime(SystemMetrics.uptimeSeconds)
                    + "  ·  " + SystemMetrics.processCount + " processes"

                SoftButton {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: Icons.power
                    onClicked: root.pageRequested("power", "")
                }
            }

            Grid {
                id: tiles

                readonly property real tileWidth: (width - spacing) / 2

                width: parent.width
                columns: 2
                spacing: 8

                QuickTile {
                    width: tiles.tileWidth
                    glyph: {
                        if (root.onEthernet)
                            return Icons.ethernet;
                        return Network.wifiEnabled ? Icons.wifi4 : Icons.wifiOff;
                    }
                    title: root.onEthernet ? "Ethernet" : (Network.wifiAvailable ? "Wi-Fi" : "Network")
                    detail: {
                        if (Network.connected)
                            return Network.connection;
                        if (!Network.wifiAvailable)
                            return "Offline";
                        return Network.wifiEnabled ? "Not connected" : "Off";
                    }
                    active: root.onEthernet || (Network.wifiAvailable && Network.wifiEnabled)
                    toggleable: root.wifiTile
                    onToggled: Network.setWifiEnabled(!Network.wifiEnabled)
                    onPageRequested: root.pageRequested("network", root.onEthernet ? "ethernet" : "wifi")
                }

                QuickTile {
                    width: tiles.tileWidth
                    glyph: BluetoothService.enabled ? Icons.bluetooth : Icons.bluetoothOff
                    title: "Bluetooth"
                    detail: {
                        if (!BluetoothService.adapter)
                            return "Unavailable";
                        if (!BluetoothService.enabled)
                            return "Off";
                        if (BluetoothService.connectedDevices.length === 0)
                            return "On";
                        return BluetoothService.connectedDevices.length === 1
                            ? (BluetoothService.connectedDevices[0].name || "1 device")
                            : BluetoothService.connectedDevices.length + " devices";
                    }
                    active: BluetoothService.enabled
                    toggleable: !!BluetoothService.adapter
                    onToggled: BluetoothService.togglePower()
                    onPageRequested: root.pageRequested("bluetooth", "")
                }

                QuickTile {
                    width: tiles.tileWidth
                    glyph: NotificationService.doNotDisturb ? Icons.bellOff : Icons.bellOutline
                    title: "Do not disturb"
                    detail: NotificationService.doNotDisturb ? "Critical only" : "Off"
                    active: NotificationService.doNotDisturb
                    onToggled: NotificationService.doNotDisturb = !NotificationService.doNotDisturb
                    onPageRequested: root.pageRequested("notifications", "")
                }

                // the glyph shows the mode a click switches to
                QuickTile {
                    width: tiles.tileWidth
                    glyph: Theme.dark ? Icons.sun : Icons.moon
                    title: "Theme"
                    detail: Theme.dark ? "Dark" : "Light"
                    hasPage: false
                    onToggled: Theme.toggle()
                }
            }

            Column {
                width: parent.width
                spacing: 6

                SectionLabel {
                    text: "Audio"
                }

                AudioRow {
                    glyph: AudioStatus.volumeIcon
                    ready: AudioStatus.hasSink
                    muted: AudioStatus.muted
                    level: AudioStatus.volume
                    onMuteToggled: AudioStatus.toggleMute()
                    onLevelMoved: function(level) { AudioStatus.setVolume(level); }
                    onPageRequested: root.pageRequested("sound", "output")
                }

                AudioRow {
                    glyph: AudioStatus.micMuted ? Icons.micOff : Icons.mic
                    ready: AudioStatus.hasSource
                    muted: AudioStatus.micMuted
                    level: AudioStatus.micVolume
                    onMuteToggled: AudioStatus.toggleMicMute()
                    onLevelMoved: function(level) { AudioStatus.setMicVolume(level); }
                    onPageRequested: root.pageRequested("sound", "input")
                }
            }

            Column {
                visible: Brightness.available
                width: parent.width
                spacing: 6

                SectionLabel {
                    text: "Display"
                }

                AudioRow {
                    glyph: Icons.sun
                    ready: true
                    toggleable: false
                    hasPage: false
                    level: Brightness.level
                    onLevelMoved: function(level) { Brightness.setLevel(level); }
                }
            }

            Column {
                width: parent.width
                spacing: 6

                SectionLabel {
                    text: "System"
                }

                Row {
                    id: metrics

                    readonly property int count: Battery.available ? 4 : 3
                    readonly property real tileWidth: (width - spacing * (count - 1)) / count

                    width: parent.width
                    spacing: 8

                    MetricTile {
                        width: metrics.tileWidth
                        glyph: Icons.cpu
                        label: "CPU"
                        value: SystemMetrics.cpuUsage + "%"
                        level: SystemMetrics.cpuUsage / 100
                        accent: Theme.levelColor(SystemMetrics.cpuUsage, Theme.accent)
                        onClicked: root.pageRequested("system", "cpu")
                    }

                    MetricTile {
                        width: metrics.tileWidth
                        glyph: Icons.memory
                        label: "Memory"
                        value: SystemMetrics.memoryUsage + "%"
                        level: SystemMetrics.memoryUsage / 100
                        accent: Theme.levelColor(SystemMetrics.memoryUsage, Theme.accent)
                        onClicked: root.pageRequested("system", "memory")
                    }

                    MetricTile {
                        readonly property int percent: SystemMetrics.diskTotalKb > 0
                            ? Math.round(SystemMetrics.diskUsedKb * 100 / SystemMetrics.diskTotalKb)
                            : 0

                        width: metrics.tileWidth
                        glyph: Icons.disk
                        label: "Disk"
                        value: SystemMetrics.diskPercent
                        level: percent / 100
                        accent: Theme.levelColor(percent, Theme.accent)
                        onClicked: root.pageRequested("system", "disk")
                    }

                    MetricTile {
                        visible: Battery.available
                        width: metrics.tileWidth
                        glyph: Battery.icon
                        label: "Battery"
                        value: Battery.percent + "%"
                        level: Battery.percent / 100
                        accent: Battery.low ? Theme.error : Theme.accent
                        onClicked: root.pageRequested("battery", "")
                    }
                }
            }

            Column {
                width: parent.width
                spacing: 6

                Item {
                    width: parent.width
                    height: 16

                    SectionLabel {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Notifications"
                    }

                    UiText {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: NotificationService.unreadCount > 0
                        text: NotificationService.unreadCount + " unread"
                        color: Theme.error
                        font.pixelSize: Tokens.fontSmall
                    }
                }

                Repeater {
                    model: root.recentNotifications

                    delegate: Rectangle {
                        id: notificationRow

                        required property var modelData

                        width: parent.width
                        height: 30
                        color: rowMouse.containsMouse ? Theme.surface : "transparent"

                        Rectangle {
                            x: 2
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !notificationRow.modelData.read
                            width: 5
                            height: 5
                            color: Theme.error
                        }

                        UiText {
                            id: appLabel
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            width: 84
                            text: notificationRow.modelData.appLabel
                            textFormat: Text.PlainText
                            color: Theme.secondaryText
                            font.pixelSize: Tokens.fontSmall
                            elide: Text.ElideRight
                        }

                        UiText {
                            anchors.left: appLabel.right
                            anchors.leftMargin: 8
                            anchors.right: timeLabel.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: notificationRow.modelData.title
                            textFormat: Text.PlainText
                            font.pixelSize: Tokens.fontBody
                            elide: Text.ElideRight
                        }

                        UiText {
                            id: timeLabel
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            text: NotificationService.timeLabel(notificationRow.modelData.time)
                            color: Theme.mutedText
                            font.pixelSize: Tokens.fontSmall
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton
                            onClicked: root.pageRequested("notifications", "")
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 30
                    color: moreMouse.containsMouse ? Theme.surface : "transparent"

                    UiText {
                        x: root.recentNotifications.length > 0 ? 12 : 2
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.recentNotifications.length > 0 ? "View all" : "You're all caught up"
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontSmall
                    }

                    Icon {
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        text: Icons.chevronRight
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontDefault
                    }

                    MouseArea {
                        id: moreMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton
                        onClicked: root.pageRequested("notifications", "")
                    }
                }
            }
        }
    }
}
