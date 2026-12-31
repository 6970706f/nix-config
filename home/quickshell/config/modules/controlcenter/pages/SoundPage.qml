import QtQuick
import qs.components
import qs.core
import qs.modules.controlcenter
import qs.modules.views
import qs.services
import qs.style

SidePage {
    PanelHeader {
        title: "Volume"

        RoundButton {
            filled: true
            glyph: Icons.settings
            onClicked: Windows.openSettings("sound")
        }
    }

    SliderRow {
        glyph: AudioStatus.volumeIcon
        ready: AudioStatus.hasSink
        muted: AudioStatus.muted
        level: AudioStatus.volume
        onMuteToggled: AudioStatus.toggleMute()
        onLevelMoved: function(level) { AudioStatus.setVolume(level); }
    }

    Column {
        width: parent.width

        SectionTitle {
            text: "Output"
        }

        DeviceList {}
    }

    Column {
        width: parent.width

        SectionTitle {
            text: "Apps"
        }

        StreamList {}
    }

    Column {
        width: parent.width

        SectionTitle {
            text: "Input"
        }

        SliderRow {
            visible: AudioStatus.hasSource
            height: 38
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
