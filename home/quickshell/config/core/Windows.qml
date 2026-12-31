pragma Singleton

import Quickshell
import QtQuick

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

    // the power dialog, with one of Session's actions chosen
    function openPower(action) {
        Notch.close();
        const center = Screens.focused("controlCenter");
        if (center)
            Popups.toggle(center, "power");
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
