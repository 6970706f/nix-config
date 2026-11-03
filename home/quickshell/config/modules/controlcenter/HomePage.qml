import Quickshell.Bluetooth
import QtQuick
import qs.components
import qs.modules.notifications
import qs.services

PanelPage {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool bluetoothOn: !!root.adapter && root.adapter.enabled
    readonly property var connectedDevices: root.bluetoothOn
        ? root.adapter.devices.values.filter(function(device) {
            return device.connected;
        })
        : []

    readonly property bool onEthernet: NetworkStatus.kind === "ethernet"
    readonly property bool wifiTile: !root.onEthernet && NetworkStatus.wifiAvailable

    readonly property var recentNotifications: NotificationService.history.slice(0, 3)

    signal pageRequested(string page, string argument)

    implicitHeight: content.implicitHeight + surface.padding * 2

    component SectionLabel: UiText {
        height: 16
        color: Theme.subtle
        font.pixelSize: 11
    }

    Timer {
        interval: 5000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: SystemMetrics.refreshDetails()
    }

    PanelSurface {
        id: surface
        window: root

        Column {
            id: content
            width: parent.width
            spacing: 14

            PanelHeader {
                glyph: Theme.icons.nix
                title: "Control center"
                subtitle: "Up " + SystemMetrics.formatUptime(SystemMetrics.uptimeSeconds)
                    + "  ·  " + SystemMetrics.processCount + " processes"

                SoftButton {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: Theme.icons.power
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
                            return Theme.icons.ethernet;
                        return NetworkStatus.wifiEnabled ? Theme.icons.wifi4 : Theme.icons.wifiOff;
                    }
                    title: root.onEthernet ? "Ethernet" : (NetworkStatus.wifiAvailable ? "Wi-Fi" : "Network")
                    detail: {
                        if (NetworkStatus.connected)
                            return NetworkStatus.connection;
                        if (!NetworkStatus.wifiAvailable)
                            return "Offline";
                        return NetworkStatus.wifiEnabled ? "Not connected" : "Off";
                    }
                    active: root.onEthernet || (NetworkStatus.wifiAvailable && NetworkStatus.wifiEnabled)
                    toggleable: root.wifiTile
                    onToggled: NetworkStatus.setWifiEnabled(!NetworkStatus.wifiEnabled)
                    onPageRequested: root.pageRequested("network", root.onEthernet ? "ethernet" : "wifi")
                }

                QuickTile {
                    width: tiles.tileWidth
                    glyph: root.bluetoothOn ? Theme.icons.bluetooth : Theme.icons.bluetoothOff
                    title: "Bluetooth"
                    detail: {
                        if (!root.adapter)
                            return "Unavailable";
                        if (!root.bluetoothOn)
                            return "Off";
                        if (root.connectedDevices.length === 0)
                            return "On";
                        return root.connectedDevices.length === 1
                            ? (root.connectedDevices[0].name || "1 device")
                            : root.connectedDevices.length + " devices";
                    }
                    active: root.bluetoothOn
                    toggleable: !!root.adapter
                    onToggled: root.adapter.enabled = !root.adapter.enabled
                    onPageRequested: root.pageRequested("bluetooth", "")
                }

                QuickTile {
                    width: tiles.tileWidth
                    glyph: NotificationService.doNotDisturb ? Theme.icons.bellOff : Theme.icons.bellOutline
                    title: "Do not disturb"
                    detail: NotificationService.doNotDisturb ? "Critical only" : "Off"
                    active: NotificationService.doNotDisturb
                    onToggled: NotificationService.doNotDisturb = !NotificationService.doNotDisturb
                    onPageRequested: root.pageRequested("notifications", "")
                }

                QuickTile {
                    width: tiles.tileWidth
                    glyph: Theme.icons.image
                    title: "Wallpaper colors"
                    detail: Theme.switchingColors ? "Switching…" : (Theme.wallpaperColors ? "On" : "Off")
                    active: Theme.wallpaperColors
                    toggleable: !Theme.switchingColors
                    hasPage: false
                    onToggled: Theme.setWallpaperColors(!Theme.wallpaperColors)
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
                    glyph: AudioStatus.micMuted ? Theme.icons.micOff : Theme.icons.mic
                    ready: AudioStatus.hasSource
                    muted: AudioStatus.micMuted
                    level: AudioStatus.micVolume
                    onMuteToggled: AudioStatus.toggleMicMute()
                    onLevelMoved: function(level) { AudioStatus.setMicVolume(level); }
                    onPageRequested: root.pageRequested("sound", "input")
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

                    readonly property int count: BatteryStatus.available ? 4 : 3
                    readonly property real tileWidth: (width - spacing * (count - 1)) / count

                    width: parent.width
                    spacing: 8

                    MetricTile {
                        width: metrics.tileWidth
                        glyph: Theme.icons.cpu
                        label: "CPU"
                        value: SystemMetrics.cpuUsage + "%"
                        level: SystemMetrics.cpuUsage / 100
                        accent: Theme.levelColor(SystemMetrics.cpuUsage, Theme.iris)
                        onClicked: root.pageRequested("system", "cpu")
                    }

                    MetricTile {
                        width: metrics.tileWidth
                        glyph: Theme.icons.memory
                        label: "Memory"
                        value: SystemMetrics.memoryUsage + "%"
                        level: SystemMetrics.memoryUsage / 100
                        accent: Theme.levelColor(SystemMetrics.memoryUsage, Theme.iris)
                        onClicked: root.pageRequested("system", "memory")
                    }

                    MetricTile {
                        readonly property int percent: SystemMetrics.diskTotalKb > 0
                            ? Math.round(SystemMetrics.diskUsedKb * 100 / SystemMetrics.diskTotalKb)
                            : 0

                        width: metrics.tileWidth
                        glyph: Theme.icons.disk
                        label: "Disk"
                        value: SystemMetrics.diskPercent
                        level: percent / 100
                        accent: Theme.levelColor(percent, Theme.iris)
                        onClicked: root.pageRequested("system", "memory")
                    }

                    MetricTile {
                        visible: BatteryStatus.available
                        width: metrics.tileWidth
                        glyph: BatteryStatus.icon
                        label: "Battery"
                        value: BatteryStatus.percent + "%"
                        level: BatteryStatus.percent / 100
                        accent: BatteryStatus.percent <= 15 ? Theme.love : Theme.iris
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
                        color: Theme.love
                        font.pixelSize: 11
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
                            color: Theme.love
                        }

                        UiText {
                            id: appLabel
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            width: 84
                            text: notificationRow.modelData.appLabel
                            textFormat: Text.PlainText
                            color: Theme.subtle
                            font.pixelSize: 11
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
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }

                        UiText {
                            id: timeLabel
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            text: NotificationService.timeLabel(notificationRow.modelData.time)
                            color: Theme.muted
                            font.pixelSize: 11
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
                        color: Theme.subtle
                        font.pixelSize: 11
                    }

                    Icon {
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        text: Theme.icons.chevronRight
                        color: Theme.subtle
                        font.pixelSize: 13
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
