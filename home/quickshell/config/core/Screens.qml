pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick

// Which screen things happen on. Each bar registers its per-screen surfaces (launcher, control
// center, calendar) here, and IPC or keyboard-driven actions pick the one on the focused monitor.
Singleton {
    id: root

    // { "<screen name>": { "<kind>": item } }
    property var surfaces: ({})

    // the monitor Hyprland has focused; null when it can't tell (or without Hyprland, as in
    // the headless tests). Everything that acts on "the focused monitor" reads it here
    readonly property var focusedMonitor: Hyprland.focusedMonitor

    // its name, or the first screen's when Hyprland can't tell
    readonly property string focusedName: {
        if (root.focusedMonitor)
            return root.focusedMonitor.name;
        const first = Quickshell.screens[0];
        return first ? first.name : "";
    }

    readonly property var focusedScreen: Quickshell.screens.find(function(screen) {
        return screen.name === root.focusedName;
    }) || Quickshell.screens[0] || null

    // an application covers the whole of that screen. A maximized window doesn't count, which is
    // why this isn't the workspace's hasFullscreen
    function fullscreenOn(name) {
        const monitor = Hyprland.monitors.values.find(function(candidate) { return candidate.name === name; });
        const workspace = monitor ? monitor.activeWorkspace : null;
        if (workspace && workspace.toplevels.values.some(function(window) {
            return !!window.wayland && window.wayland.fullscreen;
        }))
            return true;
        const focused = ToplevelManager.activeToplevel;
        return !!focused && focused.activated && focused.fullscreen
            && focused.screens.some(function(screen) { return screen.name === name; });
    }

    // nothing is open on that screen's workspace
    function emptyOn(name) {
        const monitor = Hyprland.monitors.values.find(function(candidate) { return candidate.name === name; });
        const workspace = monitor ? monitor.activeWorkspace : null;
        return (workspace ? workspace.toplevels : ToplevelManager.toplevels).values.length === 0;
    }

    function register(screenName, kind, item) {
        const next = Object.assign({}, root.surfaces);
        next[screenName] = Object.assign({}, next[screenName] || {});
        next[screenName][kind] = item;
        root.surfaces = next;
    }

    function unregister(screenName, kind, item) {
        const forScreen = root.surfaces[screenName];
        if (!forScreen || forScreen[kind] !== item)
            return;
        const next = Object.assign({}, root.surfaces);
        next[screenName] = Object.assign({}, forScreen);
        delete next[screenName][kind];
        root.surfaces = next;
    }

    // the surface of this kind on the focused screen, falling back to any screen that has one
    function focused(kind) {
        const own = (root.surfaces[root.focusedName] || {})[kind];
        if (own)
            return own;
        for (const name in root.surfaces) {
            if (root.surfaces[name][kind])
                return root.surfaces[name][kind];
        }
        console.warn("Screens: no", kind, "is registered");
        return null;
    }
}
