pragma Singleton

import Quickshell
import Quickshell.Wayland
import QtQuick

// Open windows and the applications they belong to: the focused one for the bar, the running
// ones for the dock.
Singleton {
    id: root

    readonly property var windows: ToplevelManager.toplevels.values
    readonly property var focusedWindow: ToplevelManager.activeToplevel
    readonly property string focusedName: {
        const window = root.focusedWindow;
        if (!window || !window.activated)
            return "";
        return root.nameOf(root.entryOf(window.appId), window);
    }

    // a hidden entry only exists to give a window its icon: its title says more
    function nameOf(entry, window) {
        if (entry && (!window || !entry.noDisplay))
            return entry.name;
        return window ? window.title || window.appId || "" : "";
    }

    // the .desktop entry of a window's application, or null
    function entryOf(appId) {
        const id = String(appId || "");
        if (id.length === 0)
            return null;
        return DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id) || null;
    }

    function windowsOf(entry) {
        if (!entry)
            return [];
        const wanted = [entry.id, entry.startupClass].filter(function(name) { return !!name; })
            .map(function(name) { return String(name).toLowerCase(); });
        return root.windows.filter(function(window) {
            if (wanted.indexOf(String(window.appId || "").toLowerCase()) >= 0)
                return true;
            const owner = root.entryOf(window.appId);
            return !!owner && owner.id === entry.id;
        });
    }

    // brings the application's window to the front, the next one when it's already there, and
    // starts it when it has none
    function focusOrLaunch(entry) {
        const open = root.windowsOf(entry);
        if (open.length === 0) {
            entry.execute();
            return;
        }
        const current = open.indexOf(root.focusedWindow);
        open[(current + 1) % open.length].activate();
    }
}
