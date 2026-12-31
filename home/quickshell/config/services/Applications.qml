pragma Singleton

import Quickshell
import Quickshell.Wayland
import QtQuick

// The application of the focused window, for the bar.
Singleton {
    id: root

    readonly property var focusedWindow: ToplevelManager.activeToplevel
    readonly property string focusedName: {
        const window = root.focusedWindow;
        if (!window || !window.activated)
            return "";
        // a hidden entry only exists to give a window its icon: its title says more
        const entry = root.entryOf(window.appId);
        return entry && !entry.noDisplay ? entry.name : window.title || window.appId || "";
    }

    // the .desktop entry of a window's application, or null
    function entryOf(appId) {
        const id = String(appId || "");
        if (id.length === 0)
            return null;
        return DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id) || null;
    }
}
