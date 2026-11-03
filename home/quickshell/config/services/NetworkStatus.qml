pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property string kind: "none"
    property string connection: ""
    property bool wifiAvailable: false
    property bool wifiEnabled: false

    readonly property bool connected: root.kind !== "none"
    readonly property string icon: {
        if (root.kind === "ethernet")
            return Theme.icons.ethernet;
        return root.kind === "wifi" ? Theme.icons.network : Theme.icons.networkOff;
    }

    function setWifiEnabled(enabled) {
        if (radioProcess.running)
            return;
        root.wifiEnabled = enabled;
        radioProcess.exec(["nmcli", "radio", "wifi", enabled ? "on" : "off"]);
    }

    function parseDevice(line) {
        const first = line.indexOf(":");
        const second = line.indexOf(":", first + 1);
        return {
            type: line.slice(0, first),
            state: line.slice(first + 1, second),
            connection: line.slice(second + 1).replace(/\\(.)/g, "$1")
        };
    }

    function applyStatus(output) {
        const lines = output.split("\n");
        const devices = lines.slice(1).filter(function(line) {
            return line.length > 0;
        }).map(root.parseDevice);
        const connectedDevice = function(type) {
            return devices.find(function(device) {
                return device.type === type && device.state.startsWith("connected");
            });
        };
        const active = connectedDevice("ethernet") || connectedDevice("wifi");

        root.wifiEnabled = lines[0].trim() === "enabled";
        root.wifiAvailable = devices.some(function(device) {
            return device.type === "wifi";
        });
        root.kind = active ? active.type : "none";
        root.connection = active ? active.connection : "";
    }

    Process {
        id: networkQuery
        command: ["bash", "-c", "nmcli radio wifi; nmcli -t -f TYPE,STATE,CONNECTION device status"]
        environment: ({ LC_ALL: "C" })
        running: true

        stdout: StdioCollector {
            onStreamFinished: root.applyStatus(this.text)
        }
    }

    Process {
        id: networkMonitor
        command: ["nmcli", "monitor"]
        environment: ({ LC_ALL: "C" })
        running: true

        stdout: SplitParser {
            onRead: networkRefresh.restart()
        }

        onExited: networkMonitorRetry.start()
    }

    Process {
        id: radioProcess
        onExited: networkRefresh.restart()
    }

    Timer {
        id: networkRefresh
        interval: 250
        onTriggered: {
            if (networkQuery.running)
                restart();
            else
                networkQuery.running = true;
        }
    }

    Timer {
        id: networkMonitorRetry
        interval: 5000
        onTriggered: {
            networkMonitor.running = true;
            networkRefresh.restart();
        }
    }
}
