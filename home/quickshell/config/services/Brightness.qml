pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// The built-in screen's backlight, through brightnessctl (the same flags as the brightness keys
// in home/hyprland/config/conf/environment.lua, so the slider and the keys share one curve).
// Writes go through logind, so no udev rule is needed. On a machine without a backlight (the
// desktop) brightnessctl fails and `available` stays false. sysfs sends no change events, so
// whoever shows the level calls refresh() while visible.
Singleton {
    id: root

    readonly property string brightnessctl: Quickshell.shellPath("scripts/brightnessctl")
    readonly property var curve: ["-e4", "-n2", "-c", "backlight"]

    property bool available: false
    // 0–1, on the exponential curve
    property real level: 0

    // the slider's last value, written once the drag settles
    property real pendingLevel: -1

    function refresh() {
        if (!infoProcess.running)
            infoProcess.running = true;
    }

    function setLevel(value) {
        root.level = Math.max(0.01, Math.min(1, value));
        root.pendingLevel = root.level;
        writeDelay.restart();
    }

    // machine-readable info: device,class,current,percent%,max
    function parseInfo(text) {
        const fields = text.trim().split("\n")[0].split(",");
        const percent = fields.length >= 5 ? parseInt(fields[3]) : NaN;
        root.available = !isNaN(percent);
        // a write in flight wins over what the device reported before it
        if (root.available && root.pendingLevel < 0 && !setProcess.running)
            root.level = percent / 100;
    }

    Component.onCompleted: root.refresh()

    Timer {
        id: writeDelay
        interval: 60
        onTriggered: {
            if (root.pendingLevel < 0)
                return;
            if (setProcess.running) {
                writeDelay.restart();
                return;
            }
            setProcess.command = [root.brightnessctl, "-q"].concat(root.curve)
                .concat(["set", Math.round(root.pendingLevel * 100) + "%"]);
            root.pendingLevel = -1;
            setProcess.running = true;
        }
    }

    Process {
        id: infoProcess
        command: [root.brightnessctl, "-m"].concat(root.curve).concat(["info"])

        stdout: StdioCollector {
            onStreamFinished: root.parseInfo(this.text)
        }
    }

    Process {
        id: setProcess
    }
}
