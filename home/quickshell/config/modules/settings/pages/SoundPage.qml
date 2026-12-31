import QtQuick
import qs.components
import qs.modules.views
import qs.services

Column {
    width: parent ? parent.width : 0

    component Gap: Item {
        width: 1
        height: 10
    }

    SectionTitle {
        text: "Output"
    }

    Card {
        Column {
            width: parent.width
            spacing: 6

            SliderRow {
                x: 6
                width: parent.width - 12
                height: 38
                plainGlyph: true
                glyph: AudioStatus.volumeIcon
                ready: AudioStatus.hasSink
                muted: AudioStatus.muted
                level: AudioStatus.volume
                onMuteToggled: AudioStatus.toggleMute()
                onLevelMoved: function(level) { AudioStatus.setVolume(level); }
            }

            DeviceList {}
        }
    }

    Gap {}

    SectionTitle {
        text: "Apps"
    }

    Card {
        StreamList {}
    }

    Gap {}

    SectionTitle {
        text: "Input"
    }

    Card {
        Column {
            width: parent.width
            spacing: 6

            SliderRow {
                visible: AudioStatus.hasSource
                x: 6
                width: parent.width - 12
                height: 38
                plainGlyph: true
                glyph: AudioStatus.micIcon
                ready: AudioStatus.hasSource
                muted: AudioStatus.micMuted
                level: AudioStatus.micVolume
                onMuteToggled: AudioStatus.toggleMicMute()
                onLevelMoved: function(level) { AudioStatus.setMicVolume(level); }
            }

            DeviceList {
                sinks: false
            }
        }
    }
}
