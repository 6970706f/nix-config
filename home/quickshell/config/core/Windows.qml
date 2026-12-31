pragma Singleton

import Quickshell
import QtQuick
import qs.config
import qs.services
import qs.style

// Surfaces that stand on their own, not hanging from the bar. shell.qml creates each one while
// it's open, so a closed one costs nothing. Every button, launcher result and IPC function that
// opens one of them does it here.
Singleton {
    id: root

    // the settings app (modules/settings)
    property bool settingsOpen: false
    property string settingsPage: ""

    // page: network, sound, notifications, appearance, displays or a group of the settings
    // schema; empty keeps the one it was on
    // the pages of the settings app: its own, then one for each group of keys declared in Nix
    // that has no page here to be shown in
    readonly property var settingsPages: {
        const own = [
            { key: "network", title: "Network", glyph: Icons.wifi4, details: "Wi-Fi, cable and saved networks." },
            { key: "sound", title: "Sound", glyph: Icons.volumeHigh, details: "Output, input and the volume of each app." },
            { key: "notifications", title: "Notifications", glyph: Icons.bell, details: "How and when they show on screen." },
            { key: "appearance", title: "Appearance", glyph: Icons.appearance, details: "Changes apply right away." },
            { key: "displays", title: "Displays", glyph: Icons.monitor, details: "Resolution, refresh rate and scale." }
        ];
        const glyphs = { dock: Icons.dock, launcher: Icons.search, recording: Icons.recording, wallpaper: Icons.wallpaper, weather: Icons.partlyCloudy };
        const groups = [];
        Object.keys(Settings.schema).sort().forEach(function(name) {
            const group = Settings.schema[name].group;
            const key = group.toLowerCase();
            if (!own.concat(groups).some(function(page) { return page.key === key; }))
                groups.push({ key: key, title: group, glyph: glyphs[key] || Icons.settings, details: "" });
        });
        return own.concat(groups);
    }

    // page: one of settingsPages' keys; empty is the last one shown
    function openSettings(page) {
        Popups.closeActive();
        Notch.close();
        if (page)
            root.settingsPage = page;
        root.settingsOpen = true;
    }

    // the power dialog (modules/dialogs)
    property bool powerOpen: false
    property string powerAction: "shutdown"
    property string powerFocus: "" // the answer Enter gives now: cancel or accept

    // action: one of Session's; empty is the first. Locking doesn't come through here
    function openPower(action) {
        Popups.closeActive();
        Session.error = "";
        root.powerAction = Session.action(action) ? action : "shutdown";
        root.powerOpen = true;
    }

    function closePower() {
        root.powerOpen = false;
    }

    function togglePower() {
        if (root.powerOpen)
            root.closePower();
        else
            root.openPower("");
    }

    // the wallpaper carousel (modules/wallpaper), which follows these from the keyboard or IPC
    property bool wallpaperOpen: false
    property int wallpaperIndex: 0

    signal wallpaperStep(int offset)
    signal wallpaperApply()

    function openWallpaper() {
        Popups.closeActive();
        root.closePower();
        root.wallpaperOpen = true;
    }

    // a panel opened from the bar takes its place
    Connections {
        target: Popups

        function onActiveChanged() {
            if (Popups.active)
                root.wallpaperOpen = false;
        }
    }
}
