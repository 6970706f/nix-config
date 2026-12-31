pragma Singleton

import Quickshell
import Quickshell.Services.Mpris
import QtQuick

// What's playing, over MPRIS. The player shown is the one that started last or, when none is
// playing, the one paused last; one that is stopped has nothing to show.
Singleton {
    id: root

    // the position is on screen (core/Notch), so it has to move
    property bool positionShown: false

    // playing and paused players, the one that changed last first
    property var recent: []
    readonly property MprisPlayer player: root.recent.find(function(player) { return player.isPlaying; }) ?? root.recent[0] ?? null

    readonly property bool available: root.player !== null
    readonly property bool playing: root.player?.isPlaying ?? false

    readonly property string title: root.player?.trackTitle || "Unknown title"
    readonly property string artist: root.player?.trackArtist ?? ""
    readonly property string cover: root.player?.trackArtUrl ?? ""

    // seconds; a live stream has no length, and some players give it as 0
    readonly property bool hasPosition: root.player?.positionSupported ?? false
    readonly property bool hasLength: (root.player?.lengthSupported ?? false) && root.player.length > 0
    readonly property real position: root.hasPosition ? root.player.position : 0
    readonly property real length: root.hasLength ? root.player.length : 0

    readonly property bool canToggle: root.player?.canTogglePlaying ?? false
    readonly property bool canGoNext: root.player?.canGoNext ?? false
    readonly property bool canGoPrevious: root.player?.canGoPrevious ?? false
    readonly property bool canSeek: root.hasPosition && root.hasLength && root.player.canSeek

    function toggle() {
        if (root.canToggle)
            root.player.togglePlaying();
    }

    function next() {
        if (root.canGoNext)
            root.player.next();
    }

    function previous() {
        if (root.canGoPrevious)
            root.player.previous();
    }

    function seek(seconds) {
        if (root.canSeek)
            root.player.position = seconds;
    }

    function forget(player) {
        root.recent = root.recent.filter(function(other) { return other !== player; });
    }

    function update(player) {
        // playerctld repeats what another player already says
        if (player.dbusName === "org.mpris.MediaPlayer2.playerctld")
            return;
        const others = root.recent.filter(function(other) { return other !== player; });
        root.recent = player.playbackState === MprisPlaybackState.Stopped ? others : [player].concat(others);
    }

    Instantiator {
        model: Mpris.players

        delegate: Connections {
            required property MprisPlayer modelData

            target: modelData
            Component.onCompleted: root.update(modelData)

            function onPlaybackStateChanged() {
                root.update(modelData);
            }
        }

        onObjectRemoved: function(index, object) { root.forget(object.modelData); }
    }

    // a player only says where it is when it jumps; this has the position read again
    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: root.positionShown && root.playing
        onTriggered: root.player.positionChanged()
    }
}
