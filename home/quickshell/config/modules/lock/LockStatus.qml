import QtQuick
import qs.components
import qs.modules.bar
import qs.services
import qs.style

// Network, volume and battery where the bar has them, only to look at. The volume has its number
// because its keys work here and the notch, which would show it, is covered.
BarSide {
    id: root

    property color ink: Theme.wallpaperText

    spacing: 14

    component Reading: Row {
        id: reading

        property string glyph: ""
        property string label: ""

        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        spacing: 5

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            text: reading.glyph
            color: root.ink
            font.pixelSize: Tokens.iconBar
        }

        UiText {
            anchors.verticalCenter: parent.verticalCenter
            visible: reading.label.length > 0
            text: reading.label
            color: root.ink
            font.pixelSize: Tokens.fontBody
            font.weight: Tokens.weightMedium
            font.features: ({ tnum: 1 })
        }
    }

    Reading {
        glyph: Network.icon
    }

    Reading {
        visible: AudioStatus.hasSink
        glyph: AudioStatus.volumeIcon
        label: Math.round(AudioStatus.volume * 100) + "%"
    }

    Reading {
        visible: Battery.available
        glyph: Battery.icon
        label: Battery.percent + "%"
    }
}
