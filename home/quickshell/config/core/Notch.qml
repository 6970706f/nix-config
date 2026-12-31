pragma Singleton

import Quickshell
import QtQuick
import qs.services
import qs.style

// What the notch shows besides the time, shared by the one on every screen (modules/notch):
// whether it's open and where, and the short notices. Toasts come from NotificationService.
//
// A notice is something that just happened: { icon, label, detail } or, for a level,
// { icon, level, detail }. Services say what changed; the wording is here.
Singleton {
    id: root

    property string openOn: "" // the screen it's open on, empty when closed
    property string tab: "panel" // panel, notifications, media
    property var notice: null
    // the track beside the time: while it plays, and for a moment once paused
    readonly property bool mediaShown: Media.playing || (Media.available && mediaPause.running)

    function open(screenName, tab) {
        if (tab === "media" && !Media.available)
            tab = "panel";
        root.tab = tab || (NotificationService.unreadCount > 0 ? "notifications" : "panel");
        root.openOn = screenName;
        // the cover leads past them
        if (root.tab !== "media")
            NotificationService.markAllRead();
    }

    onTabChanged: {
        if (root.openOn.length > 0 && root.tab === "notifications")
            NotificationService.markAllRead();
    }

    function close() {
        root.openOn = "";
    }

    function show(icon, label, detail) {
        root.notice = { icon: icon, label: label, detail: detail, level: -1 };
        noticeTimer.interval = 2400;
        noticeTimer.restart();
    }

    function showLevel(icon, level, detail) {
        root.notice = { icon: icon, label: "", detail: detail, level: level };
        noticeTimer.interval = 1400;
        noticeTimer.restart();
    }

    function showVolume() {
        root.showLevel(AudioStatus.volumeIcon, AudioStatus.muted ? 0 : AudioStatus.volume,
            AudioStatus.muted ? "Muted" : Math.round(AudioStatus.volume * 100) + "%");
    }

    Timer {
        id: noticeTimer
        onTriggered: root.notice = null
    }

    Timer {
        id: mediaPause
        interval: 10000
    }

    Connections {
        target: Media

        function onPlayingChanged() {
            if (!Media.playing)
                mediaPause.restart();
        }

        function onAvailableChanged() {
            if (!Media.available && root.tab === "media")
                root.tab = "panel";
        }
    }

    Binding {
        target: Media
        property: "positionShown"
        value: root.openOn.length > 0 && root.tab === "media"
    }

    // only one thing open at a time
    Connections {
        target: Popups

        function onActiveChanged() {
            if (Popups.active)
                root.close();
        }
    }

    Connections {
        target: AudioStatus

        function onVolumeFeedback() {
            root.showVolume();
        }

        function onOutputSwitched(node) {
            root.show(AudioStatus.deviceIcon(node), AudioStatus.nodeLabel(node), "Output");
        }
    }

    Connections {
        target: NotificationService

        function onDoNotDisturbChanged() {
            // the saved state coming back on startup isn't news
            if (NotificationService.stateReady)
                root.show(Icons.doNotDisturb, "Do not disturb", NotificationService.doNotDisturb ? "On" : "Off");
        }
    }

    Connections {
        target: Wallpapers

        function onApplied(name) {
            root.show(Icons.wallpaper, name, "Applied");
        }
    }

    Connections {
        target: Displays

        function onReverted() {
            root.show(Icons.monitor, "Display", "Reverted");
        }

        function onKept() {
            root.show(Icons.monitor, "Display", "Saved for this session");
        }
    }

    // "kind|name" of the connection; empty until the first status, which isn't news either
    readonly property string network: Network.loaded && Network.available
        ? Network.kind + "|" + (Network.kind === "wifi" ? Network.wifiSsid : "")
        : ""
    property string lastNetwork: ""

    onNetworkChanged: {
        const before = root.lastNetwork;
        if (root.network.length === 0)
            return;
        root.lastNetwork = root.network;
        if (before.length === 0 || before === root.network)
            return;
        const name = before.slice(before.indexOf("|") + 1);
        if (Network.kind === "ethernet")
            root.show(Icons.ethernet, "Cable", "Connected");
        else if (Network.kind === "wifi")
            root.show(Icons.wifi4, Network.wifiSsid, "Connected");
        else if (before.startsWith("ethernet"))
            root.show(Icons.ethernet, "Cable", "Disconnected");
        else if (!Network.wifiEnabled)
            root.show(Icons.wifiOff, "Wi-Fi", "Off");
        else if (Network.connectingTo.length === 0)
            root.show(Icons.networkOff, name, "Disconnected");
    }

    Connections {
        target: Network

        function onConnectingToChanged() {
            if (Network.connectingTo.length > 0)
                root.show(Icons.wifi4, Network.connectingTo, "Connecting…");
        }

        function onConnectionFailed(ssid, reason) {
            root.show(Icons.networkOff, ssid, reason);
        }
    }
}
