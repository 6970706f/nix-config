import Quickshell
import QtQuick
import qs.components
import qs.modules.bar
import qs.services

BarPopup {
    id: root

    property int batteryPercent: 0
    property string batteryStatus: "Unknown"
    property string batteryModel: "Battery"

    readonly property color batteryAccent: root.batteryStatus === "Charging"
        ? Theme.mint
        : (root.batteryPercent <= 15 ? Theme.love : (root.batteryPercent <= 30 ? Theme.gold : Theme.mint))

    implicitWidth: 290
    implicitHeight: 186

    function openPanel() { visible = true; }
    function togglePanel() {
        if (visible) closePanel();
        else openPanel();
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.closePanel()
    }

    PanelSurface {
        window: root
        accent: root.batteryAccent

        Column {
            anchors.fill: parent
            spacing: 14

            PanelHeader {
                glyph: root.batteryStatus === "Charging" ? Theme.icons.batteryCharging : Theme.icons.battery
                accent: root.batteryAccent
                title: "Battery"
                subtitle: root.batteryModel
            }

            Row {
                spacing: 8

                UiText {
                    id: percentLabel
                    text: root.batteryPercent + "%"
                    font.pixelSize: 44
                }

                UiText {
                    anchors.baseline: percentLabel.baseline
                    text: root.batteryStatus
                    color: root.batteryAccent
                    font.pixelSize: 13
                }
            }

            MeterBar {
                width: parent.width
                height: 14
                value: root.batteryPercent / 100
                accent: root.batteryAccent
            }
        }
    }
}
