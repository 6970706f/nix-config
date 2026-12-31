pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.config

// The images in the wallpaper folder and the one on each monitor, which awww knows. Nothing here
// changes the wallpaper until apply().
Singleton {
    id: root

    readonly property string directorySetting: Settings.values["wallpaper.directory"]

    property var items: [] // { path, name }, by name
    property bool loading: false
    property string error: ""
    property var current: ({}) // the path on each monitor, by the monitor's name
    property bool applying: false
    property string applyingPath: ""

    signal applied(string name)

    // asks awww again what's on each monitor: something else may have changed it
    function refreshCurrent() {
        if (!query.running)
            query.running = true;
    }

    function refresh() {
        root.refreshCurrent();
        if (scan.running)
            return;
        root.loading = true;
        root.error = "";
        scan.running = true;
    }

    function fileName(path) {
        return String(path || "").split("/").pop();
    }

    function url(path) {
        return path ? "file://" + encodeURI(path).replace(/#/g, "%23").replace(/\?/g, "%3F") : "";
    }

    function apply(path) {
        if (root.applying || !path)
            return;
        root.error = "";
        root.applying = true;
        root.applyingPath = path;
        setter.exec([Quickshell.shellPath("scripts/wallpaper-apply"), path]);
    }

    // ": DP-3: 3440x1440, scale: 1, currently displaying: image: /path", one line per monitor
    function parseQuery(text) {
        const found = ({});
        String(text || "").split("\n").forEach(function(line) {
            const match = line.match(/^:?\s*([^:\s]+):.*currently displaying: image: (.+)$/);
            if (match)
                found[match[1]] = match[2];
        });
        return found;
    }

    Component.onCompleted: root.refreshCurrent()

    Process {
        id: scan
        command: [Quickshell.shellPath("scripts/wallpaper-scan"), Settings.expandPath(root.directorySetting)]
        stdout: StdioCollector {
            id: scanOutput
        }
        onExited: function(exitCode, exitStatus) {
            root.loading = false;
            root.items = String(scanOutput.text || "").split("\u0000").filter(function(path) { return path.length > 0; })
                .map(function(path) { return { path: path, name: root.fileName(path) }; });
            if (exitCode !== 0 && root.items.length === 0)
                root.error = root.directorySetting + " doesn't exist";
            else if (root.items.length === 0)
                root.error = "No images in " + root.directorySetting;
        }
    }

    Process {
        id: query
        command: [Quickshell.shellPath("scripts/awww"), "query"]
        stdout: StdioCollector {
            id: queryOutput
        }
        onExited: root.current = root.parseQuery(queryOutput.text)
    }

    Process {
        id: setter
        stderr: StdioCollector {
            id: setterErrors
        }
        onExited: function(exitCode, exitStatus) {
            root.applying = false;
            if (exitCode === 0) {
                root.applied(root.fileName(root.applyingPath));
            } else {
                root.error = String(setterErrors.text || "").trim().split("\n")[0] || "The wallpaper couldn't be applied";
                console.warn("Wallpapers:", root.error);
            }
            query.running = true;
        }
    }
}
