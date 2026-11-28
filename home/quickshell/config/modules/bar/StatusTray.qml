import QtQuick
import qs.components
import qs.modules.notifications
import qs.services
import qs.style

BarTab {
    id: root

    property bool open: false

    signal clicked()

    leftEdge: true

    // every glyph sits in the same square slot, so the gaps between them read even whatever
    // the glyph's own width
    readonly property int glyphSize: Tokens.fontLarge
    readonly property int slotSize: 16
    readonly property int sidePadding: 12

    component LoadBar: Item {
        id: loadBar

        property int percent: 0

        anchors.verticalCenter: parent.verticalCenter
        width: 3
        height: 12

        Rectangle {
            anchors.fill: parent
            color: Theme.border
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: Math.max(1, Math.round(parent.height * loadBar.percent / 100))
            color: Theme.levelColor(loadBar.percent, Theme.secondaryText)

            Behavior on height {
                NumberAnimation { duration: Tokens.durationSlide }
            }
        }
    }

    component Glyph: Icon {
        anchors.verticalCenter: parent.verticalCenter
        width: root.slotSize
        height: root.slotSize
        color: Theme.secondaryText
        font.pixelSize: root.glyphSize
    }

    component Readout: UiText {
        anchors.verticalCenter: parent.verticalCenter
        font.pixelSize: Tokens.fontBody
        font.features: { "tnum": 1 }
    }

    Item {
        width: Math.ceil(content.implicitWidth) + root.sidePadding * 2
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
            x: root.sidePadding
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                visible: RecordingStatus.active
                width: 8
                height: 8
                color: Theme.error
            }

            Glyph {
                visible: AudioStatus.micMuted
                text: Icons.micOff
                color: Theme.error
            }

            // CPU and memory load, side by side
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

            Glyph {
                text: Network.icon
                color: Network.connected ? Theme.secondaryText : Theme.mutedText
            }

            Glyph {
                visible: BluetoothService.enabled
                text: Icons.bluetooth
                color: BluetoothService.connected ? Theme.text : Theme.secondaryText
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Glyph {
                    text: AudioStatus.volumeIcon
                    color: AudioStatus.muted ? Theme.mutedText : Theme.secondaryText
                }

                Readout {
                    text: {
                        if (!AudioStatus.hasSink)
                            return "--";
                        return AudioStatus.muted ? "off" : Math.round(AudioStatus.volume * 100) + "%";
                    }
                    color: AudioStatus.muted ? Theme.mutedText : Theme.text
                }
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: Battery.available
                spacing: 4

                Glyph {
                    text: Battery.icon
                    color: Battery.low ? Theme.error : Theme.secondaryText
                }

                Readout {
                    text: Battery.percent + "%"
                    color: Battery.low ? Theme.error : Theme.text
                }
            }

            NotificationIndicator {
                anchors.verticalCenter: parent.verticalCenter
                glyphSize: root.glyphSize
                slotSize: root.slotSize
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
