import Quickshell
import Quickshell.Io
import QtQuick
import "ApplicationSearch.js" as ApplicationSearch

// What's directly inside one folder, for walking into it from the launcher. The index
// (FileIndex) can't answer that: it stops after some entries per search directory.
Scope {
    id: root

    property string directory: "" // absolute; empty for none
    property var entries: [] // like FileIndex's, folders first; empty when it doesn't exist
    property string listed: "" // the directory they're from

    onDirectoryChanged: {
        root.entries = [];
        root.listed = "";
        process.running = false;
        if (root.directory.length > 0)
            process.exec([Quickshell.shellPath("scripts/app-index"), "--max-depth", "1", "--max-entries", "1000", root.directory]);
    }

    Process {
        id: process
        stdout: StdioCollector {
            id: output
        }
        onExited: {
            root.entries = ApplicationSearch.parseIndex(output.text, 1000, [root.directory]).sort(function(a, b) {
                return Number(b.isDirectory) - Number(a.isDirectory) || a.name.localeCompare(b.name);
            });
            root.listed = root.directory;
        }
    }
}
