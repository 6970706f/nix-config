pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "ApplicationSearch.js" as ApplicationSearch

// The launcher's file index, shared by every screen: runs scripts/app-index over `directories`
// and keeps the result for two minutes before indexing again.
Singleton {
    id: service

    readonly property string homeDirectory: String(Quickshell.env("HOME") || "")
    // where the launcher looks for files and folders; missing ones are skipped
    readonly property var directories: service.homeDirectory.length > 0 ? [
        service.homeDirectory + "/Documents",
        service.homeDirectory + "/Downloads",
        service.homeDirectory + "/Projects",
        service.homeDirectory + "/Desktop",
        service.homeDirectory + "/Code",
        service.homeDirectory + "/Development",
        service.homeDirectory + "/dev",
        service.homeDirectory + "/src",
        service.homeDirectory + "/Work",
        service.homeDirectory + "/Pictures",
        service.homeDirectory + "/Videos",
        service.homeDirectory + "/Music",
        service.homeDirectory + "/Public",
        service.homeDirectory + "/Templates",
        "/etc/nixos"
    ] : []

    property var entries: []
    property bool started: false
    property bool ready: false
    property double updatedAt: 0

    readonly property var command: service.directories.length === 0
        ? []
        : [Quickshell.shellPath("scripts/app-index")].concat(service.directories)

    function start() {
        if (service.command.length === 0) {
            service.ready = true;
            return;
        }
        if (indexProcess.running)
            return;

        if (service.started
                && service.updatedAt > 0
                && Date.now() - service.updatedAt < 120000)
            return;

        service.started = true;
        service.ready = false;
        indexProcess.running = true;
    }

    // app-index prints NUL-separated "f|d<TAB>path" records
    function parse(output) {
        const lines = String(output || "").split("\u0000");
        const parsed = [];
        const seenPaths = ({});
        for (let i = 0; i < lines.length && parsed.length < 3000; i++) {
            const line = lines[i];
            const separator = line.indexOf("\t");
            if (separator < 1)
                continue;
            const kind = line.slice(0, separator);
            const path = line.slice(separator + 1).replace(/\r$/, "");
            if ((kind !== "f" && kind !== "d") || !path || path === service.homeDirectory || seenPaths[path])
                continue;
            if (ApplicationSearch.isHiddenPath(path))
                continue;
            seenPaths[path] = true;
            parsed.push({
                type: kind === "d" ? "directory" : "file",
                id: "file:" + path,
                name: ApplicationSearch.fileName(path),
                path: path,
                isDirectory: kind === "d",
                icon: kind === "d" ? "folder" : "text-x-generic",
                details: path,
                categories: []
            });
        }
        service.entries = parsed;
        service.updatedAt = Date.now();
        service.ready = true;
    }

    Process {
        id: indexProcess
        command: service.command
        stdout: StdioCollector {
            onStreamFinished: service.parse(this.text)
        }
        onExited: function(exitCode, exitStatus) {
            if (!service.ready) {
                service.updatedAt = Date.now();
                service.ready = true;
            }
        }
    }
}
