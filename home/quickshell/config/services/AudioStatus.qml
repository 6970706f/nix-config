pragma Singleton

import Quickshell
import Quickshell.Services.Pipewire
import QtQuick

Singleton {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource

    readonly property bool hasSink: !!root.sink && !!root.sink.audio
    readonly property bool muted: root.hasSink && root.sink.audio.muted
    readonly property real volume: root.hasSink ? root.sink.audio.volume : 0
    readonly property string volumeIcon: {
        if (root.muted || !root.hasSink)
            return Theme.icons.volumeOff;
        return root.volume < 0.5 ? Theme.icons.volumeMid : Theme.icons.volumeHigh;
    }

    readonly property bool hasSource: !!root.source && !!root.source.audio
    readonly property bool micMuted: root.hasSource && root.source.audio.muted
    readonly property real micVolume: root.hasSource ? root.source.audio.volume : 0

    function clamp(value) {
        return Math.max(0, Math.min(1, value));
    }

    function setVolume(value) {
        if (root.hasSink)
            root.sink.audio.volume = root.clamp(value);
    }

    function adjustVolume(delta) {
        root.setVolume(root.volume + delta);
    }

    function toggleMute() {
        if (root.hasSink)
            root.sink.audio.muted = !root.sink.audio.muted;
    }

    function setMicVolume(value) {
        if (root.hasSource)
            root.source.audio.volume = root.clamp(value);
    }

    function toggleMicMute() {
        if (root.hasSource)
            root.source.audio.muted = !root.source.audio.muted;
    }

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource]
    }
}
