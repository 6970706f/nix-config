pragma Singleton

import Quickshell
import QtQuick
import qs.services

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

    function openWallpaper() {
        Notch.close();
        const launcher = Screens.focused("launcher");
        if (!launcher)
            return;
        Popups.closeActive(launcher);
        launcher.openWithQuery("wall");
    }
}
