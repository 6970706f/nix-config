import QtQuick
import qs.components
import qs.services
import qs.style

PanelPage {
    id: root

    readonly property color batteryAccent: Battery.charging
        ? Theme.success
        : (Battery.percent <= Battery.lowThreshold ? Theme.error : (Battery.percent <= 30 ? Theme.warning : Theme.success))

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
                glyph: Battery.charging ? Icons.batteryCharging : Icons.battery
                accent: root.batteryAccent
                title: "Battery"
                subtitle: Battery.model
            }

            Row {
                spacing: 8

                UiText {
                    id: percentLabel
                    text: Battery.percent + "%"
                    font.pixelSize: root.percentSize
                }

                UiText {
                    anchors.baseline: percentLabel.baseline
                    text: Battery.status
                    color: root.batteryAccent
                    font.pixelSize: Tokens.fontDefault
                }
            }

            MeterBar {
                width: parent.width
                height: 14
                value: Battery.percent / 100
                accent: root.batteryAccent
            }
        }
    }
}
