pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.style

Singleton {
    id: root

    property bool available: false
    property int percent: 0
    property string status: "Unknown"
    property string model: "Battery"
    property string icon: Icons.batteryUnknown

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
                    root.icon = root.status === "Charging" ? Icons.batteryCharging
                        : (root.percent >= 90 ? Icons.battery
                        : (root.percent >= 70 ? Icons.battery70
                        : (root.percent >= 50 ? Icons.battery50
                        : (root.percent >= 30 ? Icons.battery30
                        : (root.percent >= 10 ? Icons.battery10 : Icons.batteryEmpty)))));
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
