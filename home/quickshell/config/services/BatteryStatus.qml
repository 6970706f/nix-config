pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property bool available: false
    property int percent: 0
    property string status: "Unknown"
    property string model: "Battery"
    property string icon: "󰂑"

    readonly property bool charging: root.status === "Charging"

    Process {
        id: batteryProcess
        command: [Quickshell.shellPath("scripts/battery-status")]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                const fields = this.text.trim().split("|");
                root.available = fields.length >= 3 && fields[0].length > 0;
                if (root.available) {
                    root.percent = Math.max(0, Math.min(100, parseInt(fields[0]) || 0));
                    root.status = fields[1] || "Unknown";
                    root.model = fields[2] || "Battery";
                    root.icon = root.status === "Charging" ? "󰂄"
                        : (root.percent >= 90 ? "󰁹"
                        : (root.percent >= 70 ? "󰂀"
                        : (root.percent >= 50 ? "󰁾"
                        : (root.percent >= 30 ? "󰁼"
                        : (root.percent >= 10 ? "󰁺" : "󰂎")))));
                }
            }
        }
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: {
            if (!batteryProcess.running)
                batteryProcess.running = true;
        }
    }
}
