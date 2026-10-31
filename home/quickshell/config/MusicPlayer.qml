import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick
import QtQuick.Controls

Item {
    id: root

    // Window anchoring is supplied by the existing bar.
    property var anchorWindow: null

    signal closeOtherPanelsRequested()

    property int volumePercent: 35
    property real trackPosition: 0

    readonly property var spotifastPlayer: Mpris.players.values.find(function(player) {
        const dbusName = String(player.dbusName || "").toLowerCase();
        const identity = String(player.identity || "").toLowerCase();
        const desktopEntry = String(player.desktopEntry || "").toLowerCase();

        return dbusName.indexOf("spotifast") !== -1
            || identity.indexOf("spotifast") !== -1
            || desktopEntry.indexOf("spotifast") !== -1;
    }) || null

    readonly property bool trackAvailable: root.spotifastPlayer !== null
        && String(root.spotifastPlayer.trackTitle || "").trim().length > 0
    readonly property bool isPlaying: root.spotifastPlayer !== null
        && root.spotifastPlayer.isPlaying
    readonly property real trackLength: root.spotifastPlayer !== null && root.spotifastPlayer.lengthSupported
        ? root.spotifastPlayer.length
        : 0
    readonly property bool canSeek: root.spotifastPlayer !== null
        && root.spotifastPlayer.canSeek
        && root.spotifastPlayer.positionSupported
        && root.trackLength > 0

    height: Theme.tabHeight
    visible: width >= 130

    readonly property int panelWidth: 460
    readonly property int panelLeft: {
        if (!root.anchorWindow)
            return 0;

        // Re-read the anchor on open: bar tabs shift as their content changes.
        playerPanel.visible;
        const point = barContent.mapToItem(root.anchorWindow.contentItem, 0, 0);
        const maximumX = Math.max(0, root.anchorWindow.width - root.panelWidth);
        return Math.max(0, Math.min(
            point.x + barContent.width / 2 - root.panelWidth / 2,
            maximumX
        ));
    }

    function openPanel() {
        root.closeOtherPanelsRequested();
        playerPanel.visible = true;
    }

    function closePanel() {
        playerPanel.visible = false;
    }

    function togglePanel() {
        if (playerPanel.visible)
            root.closePanel();
        else
            root.openPanel();
    }

    function runPrevious() {
        const player = root.spotifastPlayer;
        if (!player)
            return;
        if (player.canGoPrevious)
            player.previous();
        else if (!previousFallback.running)
            previousFallback.running = true;
    }

    function runPlayPause() {
        const player = root.spotifastPlayer;
        if (!player)
            return;
        if (player.canTogglePlaying)
            player.togglePlaying();
        else if (!playPauseFallback.running)
            playPauseFallback.running = true;
    }

    function runNext() {
        const player = root.spotifastPlayer;
        if (!player)
            return;
        if (player.canGoNext)
            player.next();
        else if (!nextFallback.running)
            nextFallback.running = true;
    }

    function openApp() {
        Quickshell.execDetached({
            command: root.spotifastPlayer ? ["spotifast", "show"] : ["spotifast"]
        });
        root.closePanel();
    }

    // Mpris only refreshes the position when asked, to avoid constant updates nobody reads.
    function refreshPosition() {
        const player = root.spotifastPlayer;
        if (!player)
            return;
        player.positionChanged();
        root.trackPosition = player.position;
    }

    function seekTo(seconds) {
        if (!root.canSeek)
            return;
        root.spotifastPlayer.position = seconds;
        root.trackPosition = seconds;
    }

    function formatTime(seconds) {
        const total = Math.max(0, Math.floor(seconds));
        const minutes = Math.floor(total / 60);
        const clock = (minutes % 60) + ":" + String(total % 60).padStart(2, "0");
        if (minutes < 60)
            return clock;
        return Math.floor(minutes / 60) + ":" + String(minutes % 60).padStart(2, "0") + clock.slice(clock.indexOf(":"));
    }

    function refreshVolume() {
        if (!readNowPlaying.running)
            readNowPlaying.running = true;
    }

    function parseVolume(rawOutput) {
        const fields = String(rawOutput || "").trim().split("\t");
        if (fields.length < 7)
            return;

        const parsed = Number(fields[6]);
        if (Number.isFinite(parsed))
            root.volumePercent = Math.max(0, Math.min(100, Math.round(parsed)));
    }

    function applyVolume(value) {
        const percent = Math.max(0, Math.min(100, Math.round(value)));
        root.volumePercent = percent;
        if (!setVolumeProcess.running)
            setVolumeProcess.running = true;
    }

    Process {
        id: previousFallback
        command: ["spotifast", "previous"]
        running: false
    }

    Process {
        id: playPauseFallback
        command: ["spotifast", "play-pause"]
        running: false
    }

    Process {
        id: nextFallback
        command: ["spotifast", "next"]
        running: false
    }

    // Read the documented raw status only when the popup opens. No polling loop is used.
    Process {
        id: readNowPlaying
        command: ["spotifast", "now-playing", "--raw"]
        running: false
        stdout: StdioCollector {
            id: nowPlayingOutput
        }
        onExited: function(exitCode, exitStatus) {
            if (exitCode === 0)
                root.parseVolume(nowPlayingOutput.text);
        }
    }

    Process {
        id: setVolumeProcess
        command: ["spotifast", "volume", String(root.volumePercent)]
        running: false
    }

    Item {
        id: barContent
        anchors.left: parent.left
        width: Math.min(parent.width, barTab.width)
        height: parent.height
        clip: true

        Rectangle {
            anchors.fill: parent
            color: barMouse.containsMouse ? Theme.raised : "transparent"
        }

        BarTab {
            id: barTab
            width: Math.min(barContent.parent.width, implicitWidth)
            sidePadding: 0
            spacing: 8
            rightEdge: true

            Rectangle {
                clip: true
                id: barCover
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.tabHeight
                height: Theme.tabHeight
                color: Theme.raised

                Image {
                    id: barCoverImage
                    anchors.fill: parent
                    source: root.spotifastPlayer ? root.spotifastPlayer.trackArtUrl : ""
                    asynchronous: true
                    cache: true
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 64
                    sourceSize.height: 64
                    smooth: true
                }

                Icon {
                    anchors.centerIn: parent
                    visible: barCoverImage.status !== Image.Ready
                    text: Theme.icons.musicNote
                    color: Theme.iris
                    font.pixelSize: 14
                }
            }

            Row {
                id: musicMetadata
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                rightPadding: 10

                UiText {
                    id: musicTitleLabel
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(150, implicitWidth)
                    text: root.trackAvailable ? root.spotifastPlayer.trackTitle : "Spotifast"
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                UiText {
                    id: musicArtistLabel
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(150, implicitWidth)
                    text: root.trackAvailable
                        ? root.spotifastPlayer.trackArtist
                        : (root.spotifastPlayer ? "Nothing playing" : "Closed")
                    color: Theme.subtle
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }
        }

        MouseArea {
            id: barMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton
            onClicked: root.togglePanel()
        }
    }

    PopupWindow {
        id: playerPanel
        width: root.panelWidth
        height: 168
        color: "transparent"
        visible: false
        grabFocus: true

        anchor.window: root.anchorWindow
        anchor.rect.x: root.panelLeft
        anchor.rect.y: root.anchorWindow ? root.anchorWindow.height : 36

        onVisibleChanged: {
            if (visible)
                root.refreshVolume();
        }

        Timer {
            interval: 1000
            repeat: true
            triggeredOnStart: true
            running: playerPanel.visible && root.trackAvailable && !timeSlider.pressed
            onTriggered: root.refreshPosition()
        }

        Shortcut {
            sequence: "Escape"
            context: Qt.WindowShortcut
            enabled: playerPanel.visible
            onActivated: root.closePanel()
        }

        Shortcut {
            sequence: "Space"
            context: Qt.WindowShortcut
            enabled: playerPanel.visible && root.trackAvailable
            autoRepeat: false
            onActivated: root.runPlayPause()
        }

        Shortcut {
            sequence: "Right"
            context: Qt.WindowShortcut
            enabled: playerPanel.visible && root.trackAvailable
            autoRepeat: false
            onActivated: root.runNext()
        }

        Shortcut {
            sequence: "Left"
            context: Qt.WindowShortcut
            enabled: playerPanel.visible && root.trackAvailable
            autoRepeat: false
            onActivated: root.runPrevious()
        }

        Shortcut {
            sequences: ["Return", "Enter"]
            context: Qt.WindowShortcut
            enabled: playerPanel.visible && !root.trackAvailable
            autoRepeat: false
            onActivated: root.openApp()
        }

        PanelSurface {
            id: playerSurface
            window: playerPanel
            accent: Theme.iris
            padding: 0

            // Shown instead of the controls while there is no track to control.
            Column {
                anchors.centerIn: parent
                width: parent.width - 48
                spacing: 6
                visible: !root.trackAvailable

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Theme.icons.musicNote
                    color: Theme.muted
                    font.pixelSize: 32
                }

                Item {
                    width: 1
                    height: 4
                }

                UiText {
                    width: parent.width
                    text: root.spotifastPlayer ? "Nothing playing" : "Spotifast is closed"
                    font.pixelSize: 18
                    horizontalAlignment: Text.AlignHCenter
                }

                UiText {
                    width: parent.width
                    text: root.spotifastPlayer ? "Pick something to listen to" : "Open it to start listening"
                    color: Theme.subtle
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                }

                Item {
                    width: 1
                    height: 6
                }

                SoftButton {
                    anchors.horizontalCenter: parent.horizontalCenter
                    implicitHeight: 36
                    variant: "accent"
                    accent: Theme.iris
                    glyph: Theme.icons.music
                    label: "Open Spotifast"
                    onClicked: root.openApp()
                }
            }

            // Cover flush with the card on the left, everything else stacked beside it.
            Rectangle {
                id: artworkFrame
                x: 1
                y: 2
                width: 165
                height: 165
                visible: root.trackAvailable
                clip: true
                color: Theme.raised

                Image {
                    id: artworkImage
                    anchors.fill: parent
                    source: root.spotifastPlayer ? root.spotifastPlayer.trackArtUrl : ""
                    asynchronous: true
                    cache: true
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    visible: status === Image.Ready
                }

                Icon {
                    anchors.centerIn: parent
                    text: Theme.icons.musicNote
                    color: Theme.iris
                    font.pixelSize: 36
                    visible: artworkImage.status !== Image.Ready
                }
            }

            Item {
                anchors.left: artworkFrame.right
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: 12
                anchors.bottomMargin: 10
                visible: root.trackAvailable

                Column {
                    width: parent.width
                    spacing: 2

                    UiText {
                        text: root.isPlaying ? "Now playing" : "Paused"
                        color: Theme.iris
                        font.pixelSize: 11
                    }

                    UiText {
                        width: parent.width
                        text: root.spotifastPlayer ? root.spotifastPlayer.trackTitle : ""
                        font.pixelSize: 16
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    UiText {
                        width: parent.width
                        text: root.spotifastPlayer ? root.spotifastPlayer.trackArtist : ""
                        font.pixelSize: 12
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    UiText {
                        width: parent.width
                        text: root.spotifastPlayer ? root.spotifastPlayer.trackAlbum : ""
                        color: Theme.subtle
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }
                }

                Item {
                    id: timeRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: controlsRow.top
                    anchors.bottomMargin: 4
                    height: 22

                    UiText {
                        id: elapsedLabel
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.trackLength > 0
                            ? root.formatTime(timeSlider.pressed ? timeSlider.value : root.trackPosition)
                            : "--:--"
                        font.pixelSize: 11
                    }

                    SoftSlider {
                        id: timeSlider
                        anchors.left: elapsedLabel.right
                        anchors.right: lengthLabel.left
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        height: parent.height
                        from: 0
                        to: Math.max(1, root.trackLength)
                        enabled: root.canSeek
                        value: root.trackLength > 0 ? root.trackPosition : 0
                        onPressedChanged: {
                            if (!pressed)
                                root.seekTo(value);
                        }
                    }

                    UiText {
                        id: lengthLabel
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.trackLength > 0 ? root.formatTime(root.trackLength) : "--:--"
                        color: Theme.subtle
                        font.pixelSize: 11
                    }
                }

                Row {
                    id: controlsRow
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    height: 32
                    spacing: 4

                    SoftButton {
                        variant: "ghost"
                        glyph: Theme.icons.previous
                        fontSize: 13
                        onClicked: root.runPrevious()
                    }

                    Rectangle {
                        width: 32
                        height: 32
                        color: playPauseMouse.containsMouse ? Qt.darker(Theme.iris, 1.18) : Theme.iris

                        Icon {
                            anchors.centerIn: parent
                            text: root.spotifastPlayer && root.spotifastPlayer.isPlaying
                                ? Theme.icons.pause
                                : Theme.icons.play
                            color: Theme.onAccent
                            font.pixelSize: 16
                        }

                        MouseArea {
                            id: playPauseMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.runPlayPause()
                        }
                    }

                    SoftButton {
                        variant: "ghost"
                        glyph: Theme.icons.next
                        fontSize: 13
                        onClicked: root.runNext()
                    }
                }

                Item {
                    anchors.left: controlsRow.right
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 12
                    height: 32

                    Icon {
                        id: volumeIcon
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16
                        text: Theme.icons.volumeHigh
                        color: Theme.subtle
                        font.pixelSize: 13
                    }

                    SoftSlider {
                        id: volumeSlider
                        anchors.left: volumeIcon.right
                        anchors.right: volumeLabel.left
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        from: 0
                        to: 100
                        stepSize: 1
                        accent: Theme.iris
                        value: root.volumePercent
                        onMoved: root.volumePercent = Math.round(value)
                        onPressedChanged: {
                            if (!pressed)
                                root.applyVolume(value);
                        }
                    }

                    UiText {
                        id: volumeLabel
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 30
                        text: root.volumePercent + "%"
                        font.pixelSize: 11
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }
        }
    }
}
