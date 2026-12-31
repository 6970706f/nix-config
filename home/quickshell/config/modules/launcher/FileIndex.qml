pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.config
import "ApplicationSearch.js" as ApplicationSearch

// The launcher's file index, shared by every screen: runs scripts/app-index over `directories`
// and keeps the result for two minutes before indexing again.
Singleton {
    id: service

    readonly property string homeDirectory: String(Quickshell.env("HOME") || "")
    // where the launcher looks for files and folders (launcher.searchDirectories); missing
    // ones are skipped
    readonly property var directories: service.homeDirectory.length > 0
        ? Settings.values["launcher.searchDirectories"].map(Settings.expandPath)
        : []

    property var entries: []
    property bool started: false
    property bool ready: false
    property double updatedAt: 0

    readonly property var command: service.directories.length === 0
        ? []
        : [Quickshell.shellPath("scripts/app-index"),
            "--max-depth", String(Settings.values["launcher.fileIndex.maxDepth"]),
            "--max-entries", String(Settings.values["launcher.fileIndex.maxEntries"])]
            .concat(service.directories)

    // different settings mean a different index: build it again on the next open
    onCommandChanged: service.updatedAt = 0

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

    function parse(output) {
        service.entries = ApplicationSearch.parseIndex(output, 3000, [service.homeDirectory]);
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
