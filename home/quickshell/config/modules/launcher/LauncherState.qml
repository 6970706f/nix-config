import Quickshell
import Quickshell.Io
import QtQuick
import "ApplicationSearch.js" as ApplicationSearch

// Favorites, launch counts and usage history, kept in app-launcher.json.
Scope {
    id: state

    property string homeDirectory: ""

    property var launchCounts: ({})
    property var favoriteIds: []
    property var usageHistory: []
    property bool ready: false
    property bool saveQueued: false

    // only plain files under $HOME that don't look like secrets go into the history
    function isRememberablePath(path) {
        return state.homeDirectory.length > 0
            && path.startsWith(state.homeDirectory + "/")
            && !ApplicationSearch.isHiddenPath(path)
            && !/(password|secret|token|credential|\.pem($|\/)|\.key($|\/))/i.test(path);
    }

    function recordHistory(type, item) {
        if (type === "app") {
            const entry = item && item.entry ? item.entry : item;
            if (!entry || !entry.id)
                return;
            const counts = Object.assign({}, state.launchCounts);
            counts[entry.id] = Number(counts[entry.id] || 0) + 1;
            state.launchCounts = counts;
            const historyEntry = {
                type: "app",
                id: String(entry.id),
                name: String(entry.name || entry.id),
                count: 1,
                lastUsed: Date.now()
            };
            const existing = state.usageHistory.find(function(candidate) {
                return candidate.type === "app" && candidate.id === historyEntry.id;
            });
            historyEntry.count += existing ? Number(existing.count || 0) : 0;
            state.usageHistory = [historyEntry].concat(state.usageHistory.filter(function(candidate) {
                return !(candidate.type === "app" && candidate.id === historyEntry.id);
            })).slice(0, 40);
        } else if ((type === "file" || type === "directory") && item && item.path) {
            const path = String(item.path);
            if (!state.isRememberablePath(path))
                return;
            const historyEntry = {
                type: "file",
                id: "file:" + path,
                path: path,
                name: String(item.name || ApplicationSearch.fileName(path)),
                isDirectory: type === "directory" || Boolean(item.isDirectory),
                count: 1,
                lastUsed: Date.now()
            };
            const existing = state.usageHistory.find(function(candidate) {
                return candidate.type === "file" && candidate.path === path;
            });
            historyEntry.count += existing ? Number(existing.count || 0) : 0;
            state.usageHistory = [historyEntry].concat(state.usageHistory.filter(function(candidate) {
                return !(candidate.type === "file" && candidate.path === path);
            })).slice(0, 40);
        }
        state.save();
    }

    function toggleFavorite(item) {
        const entry = item && item.type === "app" ? item.entry : item;
        if (!entry || !entry.id)
            return;
        let favorites = state.favoriteIds.slice();
        if (favorites.indexOf(entry.id) >= 0)
            favorites = favorites.filter(function(id) { return id !== entry.id; });
        else
            favorites.push(entry.id);
        state.favoriteIds = favorites;
        state.save();
    }

    function removeHistoryItem(item) {
        if (!item)
            return;
        state.usageHistory = state.usageHistory.filter(function(historyItem) {
            if (item.type === "app")
                return !(historyItem.type === "app" && historyItem.id === item.id);
            if (item.type === "file" || item.type === "directory")
                return !(historyItem.type === "file" && historyItem.path === item.path);
            return true;
        });
        state.save();
    }

    function clearHistory() {
        state.usageHistory = [];
        state.launchCounts = ({});
        state.save();
    }

    function save() {
        if (!state.ready) {
            state.saveQueued = true;
            return;
        }
        const saved = {
            version: 1,
            launchCounts: state.launchCounts,
            favorites: state.favoriteIds,
            history: state.usageHistory
        };
        try {
            stateFile.setText(JSON.stringify(saved));
            state.saveQueued = false;
        } catch (error) {
            console.warn("AppLauncher: could not save state:", error);
        }
    }

    function restore() {
        try {
            const raw = stateFile.text();
            if (raw && raw.trim().length > 0) {
                const saved = JSON.parse(raw);
                if (saved && typeof saved === "object") {
                    state.launchCounts = saved.launchCounts && typeof saved.launchCounts === "object"
                        ? saved.launchCounts : ({});
                    state.favoriteIds = Array.isArray(saved.favorites)
                        ? saved.favorites.filter(function(id) { return typeof id === "string"; })
                        : [];
                    state.usageHistory = Array.isArray(saved.history)
                        ? saved.history.filter(function(item) {
                            if (!item || (item.type !== "app" && item.type !== "file"))
                                return false;
                            if (item.type === "app")
                                return typeof item.id === "string";
                            return typeof item.path === "string" && state.isRememberablePath(item.path);
                        }).slice(0, 40)
                        : [];
                }
            }
        } catch (error) {
            console.warn("AppLauncher: state file is invalid; starting with an empty history.", error);
        }
        state.ready = true;
        if (state.saveQueued)
            state.save();
    }

    FileView {
        id: stateFile
        path: Quickshell.statePath("app-launcher.json")
        printErrors: false
        watchChanges: false
        onLoaded: state.restore()
        onLoadFailed: state.ready = true
        onSaveFailed: function(error) {
            console.warn("AppLauncher: persistent state write failed:", error);
        }
    }
}
