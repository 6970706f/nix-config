pragma Singleton

import Quickshell
import QtQuick

// One panel open at a time, over all screens: side panels, calendar, launcher and clipboard.
Singleton {
    id: popups

    property var active: null

    function track(popup, open) {
        if (open)
            active = popup;
        else if (active === popup)
            active = null;
    }

    function closeActive(keep) {
        Notch.close();
        if (active && active !== keep)
            active.closePanel();
    }

    function toggle(popup, argument) {
        closeActive(popup);
        popup.togglePanel(argument);
    }
}
