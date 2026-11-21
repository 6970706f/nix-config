pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property bool active: false

    FileView {
        path: String(Quickshell.env("XDG_RUNTIME_DIR") || "") + "/recording.state"
        printErrors: false
        onLoaded: root.active = true
        onLoadFailed: root.active = false
    }
}
