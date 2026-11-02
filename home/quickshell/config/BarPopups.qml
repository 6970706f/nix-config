pragma Singleton

import Quickshell
import QtQuick

// Only one bar popup is open at a time. The open one must close before the next one shows:
// Wayland only lets a grabbing popup open on top of the one that currently holds the grab.
Singleton {
    id: popups

    property var active: null

    function track(popup) {
        if (popup.visible)
            active = popup;
        else if (active === popup)
            active = null;
    }

    function closeActive(keep) {
        if (active && active !== keep)
            active.closePanel();
    }

    // The argument is for panels that open on a tab.
    function toggle(popup, argument) {
        closeActive(popup);
        popup.togglePanel(argument);
    }
}
