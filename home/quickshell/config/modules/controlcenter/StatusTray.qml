import Quickshell.Bluetooth
import QtQuick
import qs.components
import qs.modules.bar
import qs.modules.notifications
import qs.services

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
            color: Theme.stroke
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: Math.max(1, Math.round(parent.height * loadBar.percent / 100))
            color: Theme.levelColor(loadBar.percent, Theme.subtle)
        }
    }

    Item {
        width: Math.ceil(content.implicitWidth) + 14
        height: Theme.tabHeight

        Rectangle {
            anchors.fill: parent
            color: root.open || mouse.containsMouse ? Theme.raised : "transparent"
        }

        Rectangle {
            anchors.bottom: parent.bottom
            visible: root.open
            width: parent.width
            height: 2
            color: Theme.iris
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
                color: Theme.love
            }

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: AudioStatus.micMuted
                text: Theme.icons.micOff
                color: Theme.love
                font.pixelSize: 13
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
                color: NetworkStatus.connected ? Theme.subtle : Theme.muted
                font.pixelSize: 13
            }

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.bluetoothOn
                text: Theme.icons.bluetooth
                color: root.bluetoothConnected ? Theme.iris : Theme.subtle
                font.pixelSize: 13
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: AudioStatus.volumeIcon
                    color: AudioStatus.muted ? Theme.muted : Theme.subtle
                    font.pixelSize: 13
                }

                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        if (!AudioStatus.hasSink)
                            return "--";
                        return AudioStatus.muted ? "off" : Math.round(AudioStatus.volume * 100) + "%";
                    }
                    color: AudioStatus.muted ? Theme.muted : Theme.text
                    font.pixelSize: 12
                }
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: BatteryStatus.available
                spacing: 5

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: BatteryStatus.icon
                    color: BatteryStatus.percent <= 15 ? Theme.love : Theme.subtle
                    font.pixelSize: 13
                }

                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: BatteryStatus.percent + "%"
                    color: BatteryStatus.percent <= 15 ? Theme.love : Theme.text
                    font.pixelSize: 12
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
