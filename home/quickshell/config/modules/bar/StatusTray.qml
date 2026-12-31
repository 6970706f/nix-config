import QtQuick
import qs.components
import qs.services
import qs.style

// The right end of the bar: what's going on (recording, muted microphone, do not disturb), then
// one button per panel. panelRequested carries the panel's name.
BarSide {
    id: root

    property string openPanel: "" // the one open now

    signal panelRequested(string panel)

    // Padded like a BarButton's glyph, so all the icons are the same distance apart.
    component Indicator: Icon {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        leftPadding: 7
        rightPadding: 7
        filled: true
        color: Theme.wallpaperText
        font.pixelSize: Tokens.iconBar
    }

    Indicator {
        visible: RecordingStatus.active
        text: Icons.recording
    }

    Indicator {
        visible: AudioStatus.micMuted
        text: Icons.micOff
    }

    Indicator {
        visible: NotificationService.doNotDisturb
        text: Icons.doNotDisturb
    }

    BarButton {
        glyph: Network.icon
        active: root.openPanel === "network"
        onClicked: root.panelRequested("network")
    }

    BarButton {
        visible: BluetoothService.enabled
        glyph: BluetoothService.connected ? Icons.bluetoothConnected : Icons.bluetooth
        active: root.openPanel === "bluetooth"
        onClicked: root.panelRequested("bluetooth")
    }

    BarButton {
        glyph: AudioStatus.volumeIcon
        active: root.openPanel === "sound"
        onClicked: root.panelRequested("sound")
        onMiddleClicked: AudioStatus.toggleMuteWithFeedback()
        onScrolled: function(steps) { AudioStatus.adjustVolume(steps * 0.05); }
    }

    BarButton {
        visible: Battery.available
        glyph: Battery.icon
        label: Battery.percent + "%"
        active: root.openPanel === "battery"
        onClicked: root.panelRequested("battery")
    }

    BarButton {
        glyph: Icons.controlCenter
        glyphFilled: true
        active: root.openPanel === "home"
        onClicked: root.panelRequested("home")
    }

    BarButton {
        label: Clock.shortDate
        onClicked: root.panelRequested("home")
    }
}
