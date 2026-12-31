pragma Singleton

import Quickshell
import QtQuick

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
        Notch.close();
        if (active && active !== keep)
            active.closePanel();
    }

    function toggle(popup, argument) {
        closeActive(popup);
        popup.togglePanel(argument);
    }
}
