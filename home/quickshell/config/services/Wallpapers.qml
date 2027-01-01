pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.config
import qs.style

// The images in the wallpaper folder and the one on each monitor, which awww knows. Nothing here
// changes the wallpaper until apply(), except for the black and white filter: while it's on, awww
// shows a gray copy, whose path says which picture it's from, and everything here still talks
// about the original.
Singleton {
    id: root

    readonly property string directorySetting: Settings.values["wallpaper.directory"]

    property var items: [] // { path, name }, by name
    property bool loading: false
    property string error: ""
    property var current: ({}) // the path on each monitor, by the monitor's name
    property bool applying: false
    property string applyingPath: ""
    property string applyingLook: "" // the filter's, WallpaperFilter.look
    property bool announced: false // the one being applied was chosen, not just filtered
    property string copiesWanted: ""

    // the address of each picture's small copy, by the path of the original. The copies are
    // <cache>/<height><path of the original>.jpg, from scripts/wallpaper-thumbnails
    readonly property int thumbnailHeight: 436
    readonly property var thumbnailPattern: /\/quickshell-desktop\/wallpaper-thumbnails\/\d+(\/.+)\.jpg$/
    property var thumbnails: ({})

    // <cache>/<look><path of the original>.png, from scripts/wallpaper-gray
    readonly property var copyPattern: /\/quickshell-desktop\/black-and-white\/([^\/]+)(\/.+)\.png$/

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

    // for showing it small: the original, which takes longer, only while there's no thumbnail
    function thumbnailUrl(path) {
        return root.thumbnails[path] || root.url(path);
    }

    function apply(path) {
        if (root.applying || !path)
            return;
        root.announced = true;
        root.show(path, []);
    }

    function show(path, transition) {
        root.error = "";
        root.applying = true;
        root.applyingPath = path;
        root.applyingLook = WallpaperFilter.look;
        setter.exec([Quickshell.shellPath("scripts/wallpaper-apply"), path, root.applyingLook].concat(transition));
    }

    // the same wallpaper with the filter as it is now: turned on or off, or in another theme
    function refilter() {
        const path = Object.values(root.current)[0];
        if (root.applying || !path)
            return;
        root.announced = false;
        root.show(path, [Tokens.durationMove / 1000, Tokens.ease.slice(0, 4).join(",")]);
    }

    // makes the gray copies of a picture for both themes, so that turning the filter on and
    // changing the theme don't wait for them, and deletes the outdated ones of any picture
    function updateCopies(path) {
        root.copiesWanted = path;
        if (!copies.running)
            copies.exec([Quickshell.shellPath("scripts/wallpaper-gray"), "update", path].concat(WallpaperFilter.looks));
    }

    // what awww shows, by monitor: takes the originals from it and corrects the filter
    function readShown(shown) {
        const originals = ({});
        let filtered = true;
        for (const monitor in shown) {
            const copy = shown[monitor].match(root.copyPattern);
            originals[monitor] = copy ? copy[2] : shown[monitor];
            filtered = filtered && (copy ? copy[1] : "") === WallpaperFilter.look;
        }
        root.current = originals;
        if (!filtered)
            root.refilter();
        else if (!root.applying)
            root.updateCopies(WallpaperFilter.enabled ? Object.values(originals)[0] || "" : "");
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

    // at the start too, so the thumbnails are ready before the carousel opens
    Component.onCompleted: root.refresh()

    Connections {
        target: WallpaperFilter

        function onLookChanged() {
            root.refreshCurrent();
        }
    }

    Process {
        id: scan
        command: [Quickshell.shellPath("scripts/wallpaper-scan"), Settings.expandPath(root.directorySetting)]
        stdout: StdioCollector {
            id: scanOutput
        }
        onExited: function(exitCode, exitStatus) {
            root.loading = false;
            const found = String(scanOutput.text || "").split("\u0000").filter(function(path) { return path.length > 0; })
                .map(function(path) { return { path: path, name: root.fileName(path) }; });
            // the same list again would make the carousel build every picture again
            if (JSON.stringify(found) !== JSON.stringify(root.items))
                root.items = found;
            if (exitCode !== 0 && root.items.length === 0)
                root.error = root.directorySetting + " doesn't exist";
            else if (root.items.length === 0)
                root.error = "No images in " + root.directorySetting;
            if (root.items.length > 0 && !thumbnailer.running)
                thumbnailer.exec([Quickshell.shellPath("scripts/wallpaper-thumbnails"), String(root.thumbnailHeight)]
                    .concat(root.items.map(function(item) { return item.path; })));
        }
    }

    Process {
        id: thumbnailer
        stdout: StdioCollector {
            id: thumbnailerOutput
        }
        onExited: {
            const fields = String(thumbnailerOutput.text || "").split("\u0000");
            const thumbnails = ({});
            // with the time in the address, one that was made again is also loaded again
            for (let i = 0; i + 1 < fields.length; i += 2)
                thumbnails[fields[i].match(root.thumbnailPattern)[1]] = root.url(fields[i]) + "#" + fields[i + 1];
            root.thumbnails = thumbnails;
        }
    }

    Process {
        id: query
        command: [Quickshell.shellPath("scripts/awww"), "query"]
        stdout: StdioCollector {
            id: queryOutput
        }
        onExited: root.readShown(root.parseQuery(queryOutput.text))
    }

    Process {
        id: copies
        onExited: if (root.copiesWanted !== copies.command[2]) root.updateCopies(root.copiesWanted)
    }

    Process {
        id: setter
        stderr: StdioCollector {
            id: setterErrors
        }
        onExited: function(exitCode, exitStatus) {
            root.applying = false;
            if (exitCode === 0) {
                if (root.announced)
                    root.applied(root.fileName(root.applyingPath));
            } else {
                root.error = String(setterErrors.text || "").trim().split("\n")[0] || "The wallpaper couldn't be applied";
                console.warn("Wallpapers:", root.error);
            }
            // not after a failure, which asking again would only repeat
            if (exitCode === 0 || root.applyingLook !== WallpaperFilter.look)
                query.running = true;
        }
    }
}
