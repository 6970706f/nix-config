pragma Singleton

import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import qs.style

// PipeWire: the default output and input, the devices to choose from and the applications
// playing sound. Every surface with a volume control uses this one copy.
//
// `volumeFeedback` asks for the volume bar on screen. It follows changes made outside the
// shell (the volume keys go through wpctl); what the shell itself writes is marked as its own,
// because the slider under the pointer already shows it.
Singleton {
    id: root

    readonly property bool ready: Pipewire.ready

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource

    readonly property bool hasSink: !!root.sink && !!root.sink.audio
    readonly property bool muted: root.hasSink && root.sink.audio.muted
    readonly property real volume: root.hasSink ? root.sink.audio.volume : 0
    readonly property string volumeIcon: root.levelIcon(root.hasSink, root.volume, root.muted)

    readonly property bool hasSource: !!root.source && !!root.source.audio
    readonly property bool micMuted: root.hasSource && root.source.audio.muted
    readonly property real micVolume: root.hasSource ? root.source.audio.volume : 0
    readonly property string micIcon: !root.hasSource || root.micMuted || root.micVolume === 0 ? Icons.micOff : Icons.mic

    // PwNodes, sorted by name
    readonly property var outputs: root.devices(true)
    readonly property var inputs: root.devices(false)
    readonly property var streams: Pipewire.nodes.values.filter(root.isPlaybackStream).sort(function(a, b) {
        return root.applicationName(a).localeCompare(root.applicationName(b));
    })

    // when the shell last wrote a volume; the server confirms a moment later
    property real ownWriteAt: 0
    readonly property int ownWriteWindow: 400

    signal volumeFeedback()
    // the default output changed to this node while the shell was running
    signal outputSwitched(var node)

    // --- reading nodes -----------------------------------------------------------------------

    function nodeReady(node) {
        return Pipewire.ready && !!node && node.ready && !!node.audio;
    }

    function devices(sinks) {
        return Pipewire.nodes.values.filter(function(node) {
            return root.nodeReady(node) && !node.isStream && node.isSink === sinks;
        }).sort(function(a, b) {
            return root.nodeLabel(a).localeCompare(root.nodeLabel(b));
        });
    }

    function nodeLabel(node) {
        if (!node)
            return "Unavailable";
        return String(node.nickname || node.description || node.name || "Unknown device");
    }

    function nodeProperty(node, key) {
        if (!node || !node.ready || !node.properties)
            return "";
        const value = node.properties[key];
        return value === null || value === undefined ? "" : String(value);
    }

    // the glyph for what the device is, as far as PipeWire knows
    function deviceIcon(node) {
        if (!node || !node.isSink)
            return Icons.mic;
        const hints = [
            root.nodeProperty(node, "device.form-factor"),
            root.nodeProperty(node, "device.icon-name"),
            String(node.name || ""),
            root.nodeLabel(node)
        ].join(" ").toLowerCase();
        if (/head(set|phone)|earbud/.test(hints))
            return Icons.headphones;
        return /hdmi|displayport|\btv\b/.test(hints) ? Icons.tv : Icons.speaker;
    }

    function levelIcon(ready, volume, muted) {
        if (!ready || muted || volume === 0)
            return Icons.volumeOff;
        return volume < 0.4 ? Icons.volumeMid : Icons.volumeHigh;
    }

    function applicationName(node) {
        return root.nodeProperty(node, "application.name")
            || root.nodeProperty(node, "media.name")
            || root.nodeLabel(node);
    }

    function applicationIcon(node) {
        const named = root.nodeProperty(node, "application.icon-name");
        if (named.length > 0)
            return named;
        const entry = DesktopEntries.heuristicLookup(root.applicationName(node));
        return entry ? String(entry.icon || "") : "";
    }

    function isPlaybackStream(node) {
        if (!node || !node.ready || !node.isStream || !node.audio)
            return false;

        const mediaClass = root.nodeProperty(node, "media.class");
        if (mediaClass === "Stream/Output/Audio")
            return true;
        if (mediaClass === "Stream/Input/Audio" || node.isSink)
            return false;

        return Pipewire.linkGroups.values.some(function(group) {
            return group && group.source && group.source.id === node.id
                && group.target && group.target.isSink;
        });
    }

    // --- changing them -----------------------------------------------------------------------

    function clamp(value) {
        return Math.max(0, Math.min(1, value));
    }

    function setNodeVolume(node, value) {
        if (!root.nodeReady(node))
            return;
        root.ownWriteAt = Date.now();
        node.audio.volume = root.clamp(value);
    }

    function toggleNodeMute(node) {
        if (!root.nodeReady(node))
            return;
        root.ownWriteAt = Date.now();
        node.audio.muted = !node.audio.muted;
    }

    function setVolume(value) {
        root.setNodeVolume(root.sink, value);
    }

    function toggleMute() {
        root.toggleNodeMute(root.sink);
    }

    function setMicVolume(value) {
        root.setNodeVolume(root.source, value);
    }

    function toggleMicMute() {
        root.toggleNodeMute(root.source);
    }

    // for controls that don't show the level themselves (the bar's icon)
    function adjustVolume(delta) {
        root.setVolume(root.volume + delta);
        root.volumeFeedback();
    }

    function toggleMuteWithFeedback() {
        root.toggleMute();
        root.volumeFeedback();
    }

    function selectOutput(node) {
        if (root.nodeReady(node))
            Pipewire.preferredDefaultAudioSink = node;
    }

    function selectInput(node) {
        if (root.nodeReady(node))
            Pipewire.preferredDefaultAudioSource = node;
    }

    // --- telling the changes apart -----------------------------------------------------------

    function levelChanged() {
        if (!settle.running && root.hasSink && Date.now() - root.ownWriteAt > root.ownWriteWindow)
            root.volumeFeedback();
    }

    onVolumeChanged: root.levelChanged()
    onMutedChanged: root.levelChanged()
    onSinkChanged: {
        // another device brings another level, which isn't a volume change
        settle.restart();
        if (root.hasSink && startup.done)
            root.outputSwitched(root.sink);
    }

    Timer {
        id: settle
        interval: 800
        running: true
    }

    // the default output is found out some time after connecting
    Timer {
        id: startup
        property bool done: false
        interval: 3000
        running: Pipewire.ready
        onTriggered: startup.done = true
    }

    // a node only reports its level and properties while something tracks it
    PwObjectTracker {
        objects: Pipewire.nodes.values.filter(function(node) {
            return node && !!node.audio;
        })
    }
}
