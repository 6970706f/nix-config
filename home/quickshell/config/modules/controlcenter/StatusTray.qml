import Quickshell.Bluetooth
import QtQuick
import qs.components
import qs.modules.bar
import qs.modules.notifications
import qs.services
import qs.style

BarTab {
    id: root

    property bool open: false

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool bluetoothOn: !!root.adapter && root.adapter.enabled
    readonly property bool bluetoothConnected: root.bluetoothOn && root.adapter.devices.values.some(function(device) {
        return device.connected;
    })

    signal clicked()

    leftEdge: true

    component LoadBar: Item {
        id: loadBar

        property int percent: 0

        anchors.verticalCenter: parent.verticalCenter
        width: 4
        height: 15

        Rectangle {
            anchors.fill: parent
            color: Theme.border
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: Math.max(1, Math.round(parent.height * loadBar.percent / 100))
            color: Theme.levelColor(loadBar.percent, Theme.secondaryText)
        }
    }

    Item {
        width: Math.ceil(content.implicitWidth) + 14
        height: Tokens.tabHeight

        Rectangle {
            anchors.fill: parent
            color: root.open || mouse.containsMouse ? Theme.raised : "transparent"
        }

        Rectangle {
            anchors.bottom: parent.bottom
            visible: root.open
            width: parent.width
            height: Tokens.accentStrip
            color: Theme.accent
        }

        Row {
            id: content
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                visible: RecordingStatus.active
                width: 9
                height: 9
                color: Theme.error
            }

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: AudioStatus.micMuted
                text: Icons.micOff
                color: Theme.error
                font.pixelSize: Tokens.fontDefault
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                LoadBar {
                    percent: SystemMetrics.cpuUsage
                }

                LoadBar {
                    percent: SystemMetrics.memoryUsage
                }
            }

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                text: NetworkStatus.icon
                color: NetworkStatus.connected ? Theme.secondaryText : Theme.mutedText
                font.pixelSize: Tokens.fontDefault
            }

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.bluetoothOn
                text: Icons.bluetooth
                color: root.bluetoothConnected ? Theme.accent : Theme.secondaryText
                font.pixelSize: Tokens.fontDefault
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: AudioStatus.volumeIcon
                    color: AudioStatus.muted ? Theme.mutedText : Theme.secondaryText
                    font.pixelSize: Tokens.fontDefault
                }

                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        if (!AudioStatus.hasSink)
                            return "--";
                        return AudioStatus.muted ? "off" : Math.round(AudioStatus.volume * 100) + "%";
                    }
                    color: AudioStatus.muted ? Theme.mutedText : Theme.text
                    font.pixelSize: Tokens.fontBody
                }
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: BatteryStatus.available
                spacing: 5

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: BatteryStatus.icon
                    color: BatteryStatus.percent <= 15 ? Theme.error : Theme.secondaryText
                    font.pixelSize: Tokens.fontDefault
                }

                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: BatteryStatus.percent + "%"
                    color: BatteryStatus.percent <= 15 ? Theme.error : Theme.text
                    font.pixelSize: Tokens.fontBody
                }
            }

            NotificationIndicator {
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

            onClicked: function(event) {
                if (event.button === Qt.LeftButton)
                    root.clicked();
                else
                    AudioStatus.toggleMute();
            }

            onWheel: function(wheel) {
                AudioStatus.adjustVolume(wheel.angleDelta.y > 0 ? 0.05 : -0.05);
                wheel.accepted = true;
            }
        }
    }
}
