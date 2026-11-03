pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property bool active: false

    IpcHandler {
        target: "recording"

        function setActive(active: bool): void {
            root.active = active;
        }
    }

    FileView {
        path: String(Quickshell.env("XDG_RUNTIME_DIR") || "") + "/recording.state"
        printErrors: false
        onLoaded: root.active = true
        onLoadFailed: root.active = false
    }
}
