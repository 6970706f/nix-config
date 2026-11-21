pragma Singleton

import Quickshell
import QtQuick

// Standalone windows of the shell (not popups anchored to a bar). shell.qml creates each one
// while it's open, so a closed window costs nothing.
Singleton {
    // the settings app (modules/settings): IPC `settings open`, or "settings" in the launcher
    property bool settingsOpen: false
}
