import QtQuick
import qs.components
import qs.services
import qs.style

PanelPage {
    id: root

    readonly property color batteryAccent: BatteryStatus.charging
        ? Theme.success
        : (BatteryStatus.percent <= 15 ? Theme.error : (BatteryStatus.percent <= 30 ? Theme.warning : Theme.success))

    readonly property int percentSize: 44

    implicitHeight: 186

    PanelSurface {
        window: root
        accent: root.batteryAccent

        Column {
            anchors.fill: parent
            spacing: 14

            PanelHeader {
                showBack: true
                onBackClicked: root.backRequested()
                glyph: BatteryStatus.charging ? Icons.batteryCharging : Icons.battery
                accent: root.batteryAccent
                title: "Battery"
                subtitle: BatteryStatus.model
            }

            Row {
                spacing: 8

                UiText {
                    id: percentLabel
                    text: BatteryStatus.percent + "%"
                    font.pixelSize: root.percentSize
                }

                UiText {
                    anchors.baseline: percentLabel.baseline
                    text: BatteryStatus.status
                    color: root.batteryAccent
                    font.pixelSize: Tokens.fontDefault
                }
            }

            MeterBar {
                width: parent.width
                height: 14
                value: BatteryStatus.percent / 100
                accent: root.batteryAccent
            }
        }
    }
}
