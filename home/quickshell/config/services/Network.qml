pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.style

// NetworkManager, through nmcli: the one source for the bar, the control center tiles and the
// network page (which used to keep a second, independent copy of the same state).
// The status comes from scripts/network-status and is refreshed on every `nmcli monitor`
// event; the Wi-Fi list is only fetched for the network page.
Singleton {
    id: root

    // status
    property bool available: false // NetworkManager answered
    property bool refreshing: false
    property string statusError: ""
    property bool wifiEnabled: false
    property string wifiDevice: ""
    property string wifiState: "unavailable"
    property string wifiConnection: ""
    property string wifiSignal: ""
    property string wifiIp: ""
    property string ethernetDevice: ""
    property string ethernetState: "unavailable"
    property string ethernetConnection: ""
    property string ethernetIp: ""
    property string connectivity: "unknown" // full, limited, portal, none, unknown
    property var savedNetworks: [] // SSIDs with a saved profile

    readonly property bool wifiAvailable: root.wifiDevice.length > 0
    readonly property bool wifiConnected: root.wifiState.indexOf("connected") === 0
    readonly property bool ethernetConnected: root.ethernetState.indexOf("connected") === 0
    // what the machine is online through; wired wins when both are up
    readonly property string kind: root.ethernetConnected ? "ethernet" : (root.wifiConnected ? "wifi" : "none")
    readonly property bool connected: root.kind !== "none"
    readonly property string connection: root.kind === "ethernet"
        ? root.ethernetConnection
        : (root.kind === "wifi" ? root.wifiConnection : "")
    readonly property string icon: {
        if (root.kind === "ethernet")
            return Icons.ethernet;
        return root.kind === "wifi" ? Icons.network : Icons.networkOff;
    }

    // Wi-Fi networks in range: { ssid, rawSsid, bssid, signal, security, inUse, hidden },
    // in use first, then by signal
    property var networks: []
    property bool scanning: false

    // the nmcli action running now (connect, disconnect, radio…)
    property bool busy: false
    property string busyLabel: ""

    property bool listAfterRefresh: false
    readonly property string nmcli: Quickshell.shellPath("scripts/nmcli")

    signal scanFinished(bool ok)
    // output is nmcli's error text when ok is false
    signal actionFinished(bool ok, string label, string output)

    // withNetworks: also list Wi-Fi networks once the status is in (the network page)
    function refresh(withNetworks) {
        if (withNetworks)
            root.listAfterRefresh = true;
        if (statusProcess.running || actionProcess.running) {
            refreshTimer.restart();
            return;
        }
        root.refreshing = true;
        statusProcess.running = true;
    }

    function applyStatus(output, exitCode) {
        const values = ({});
        const lines = String(output || "").split(/\r?\n/);
        for (let i = 0; i < lines.length; i++) {
            const separator = lines[i].indexOf("|");
            if (separator >= 0)
                values[lines[i].substring(0, separator)] = lines[i].substring(separator + 1);
        }

        if (exitCode !== 0 || values.error) {
            root.available = false;
            root.statusError = values.error || "NetworkManager did not respond. Check whether the service is running.";
            root.wifiEnabled = false;
            root.wifiDevice = "";
            root.wifiState = "unavailable";
            root.wifiConnection = "";
            root.wifiSignal = "";
            root.wifiIp = "";
            root.ethernetDevice = "";
            root.ethernetState = "unavailable";
            root.ethernetConnection = "";
            root.ethernetIp = "";
            root.connectivity = "unknown";
            root.networks = [];
            root.listAfterRefresh = false;
            return;
        }

        root.available = true;
        root.statusError = "";
        root.wifiEnabled = values.wifi_radio === "enabled";
        root.wifiDevice = values.wifi_device || "";
        root.wifiState = values.wifi_state || "unavailable";
        root.wifiConnection = values.wifi_connection || "";
        root.wifiSignal = values.wifi_signal || "";
        root.wifiIp = values.wifi_ip || "";
        root.ethernetDevice = values.ethernet_device || "";
        root.ethernetState = values.ethernet_state || "unavailable";
        root.ethernetConnection = values.ethernet_connection || "";
        root.ethernetIp = values.ethernet_ip || "";
        root.connectivity = values.connectivity || "unknown";
        root.savedNetworks = String(values.saved_wifi || "").split("\t").filter(function(name) {
            return name.length > 0;
        });

        if (root.listAfterRefresh) {
            root.listAfterRefresh = false;
            root.scan(false);
        }
    }

    function scan(rescan) {
        if (!root.available || !root.wifiEnabled || !root.wifiAvailable) {
            root.networks = [];
            root.scanning = false;
            return;
        }
        if (root.busy || root.refreshing || scanProcess.running)
            return;

        root.scanning = true;
        scanProcess.exec([
            root.nmcli, "--terse", "--escape", "yes",
            "--fields", "IN-USE,BSSID,SSID,SIGNAL,SECURITY",
            "device", "wifi", "list",
            "--rescan", rescan ? "yes" : "no",
            "ifname", root.wifiDevice
        ]);
    }

    // nmcli --escape yes: ':' separates fields, '\' escapes
    function splitFields(line) {
        const fields = [];
        let current = "";
        let escaped = false;
        for (let i = 0; i < line.length; i++) {
            const character = line.charAt(i);
            if (escaped) {
                current += character;
                escaped = false;
            } else if (character === "\\") {
                escaped = true;
            } else if (character === ":") {
                fields.push(current);
                current = "";
            } else {
                current += character;
            }
        }
        if (escaped)
            current += "\\";
        fields.push(current);
        return fields;
    }

    // one entry per network (several access points of one network collapse into the best one)
    function parseNetworks(output) {
        const entries = [];
        const lines = String(output || "").split(/\r?\n/);
        for (let i = 0; i < lines.length; i++) {
            if (lines[i].length === 0)
                continue;
            const fields = root.splitFields(lines[i]);
            if (fields.length < 5)
                continue;

            const rawSsid = fields[2] || "";
            const hidden = rawSsid.length === 0 || rawSsid === "--";
            const parsedSignal = parseInt(fields[3], 10);
            const entry = {
                ssid: hidden ? "Hidden network" : rawSsid,
                rawSsid: rawSsid,
                bssid: fields[1] || "",
                signal: isNaN(parsedSignal) ? 0 : parsedSignal,
                security: fields.slice(4).join(":") || "--",
                inUse: fields[0] === "*",
                hidden: hidden
            };

            const existingIndex = entries.findIndex(function(existing) {
                return existing.rawSsid === rawSsid
                    && existing.security === entry.security
                    && (!hidden || existing.bssid === entry.bssid);
            });
            if (existingIndex < 0)
                entries.push(entry);
            else if (entry.inUse || (!entries[existingIndex].inUse && entry.signal > entries[existingIndex].signal))
                entries[existingIndex] = entry;
        }

        return entries.sort(function(a, b) {
            if (a.inUse !== b.inUse)
                return a.inUse ? -1 : 1;
            if (a.signal !== b.signal)
                return b.signal - a.signal;
            return a.ssid.localeCompare(b.ssid);
        });
    }

    // "" when it started; otherwise why it didn't: "busy" (another action) or "querying"
    function run(command, label, environment, input) {
        if (root.busy || actionProcess.running)
            return "busy";
        if (root.refreshing || root.scanning || statusProcess.running || scanProcess.running)
            return "querying";

        root.busyLabel = label;
        root.busy = true;
        actionProcess.exec({
            command: command,
            environment: environment || ({ LC_ALL: "C" })
        });
        if (input !== undefined)
            actionProcess.write(input);
        return "";
    }

    function setWifiEnabled(enabled) {
        const started = root.run([root.nmcli, "radio", "wifi", enabled ? "on" : "off"],
            enabled ? "Enabling Wi-Fi…" : "Disabling Wi-Fi…");
        // the tile flips at once instead of waiting for the next status
        if (started === "")
            root.wifiEnabled = enabled;
        return started;
    }

    function disconnectWifi() {
        if (!root.wifiAvailable)
            return "busy";
        return root.run([root.nmcli, "device", "disconnect", root.wifiDevice], "Disconnecting Wi-Fi…");
    }

    function toggleEthernet() {
        if (root.ethernetDevice.length === 0)
            return "busy";
        if (root.ethernetConnected)
            return root.run([root.nmcli, "device", "disconnect", root.ethernetDevice], "Disconnecting Ethernet…");
        return root.run([root.nmcli, "device", "connect", root.ethernetDevice], "Enabling Ethernet…");
    }

    // network: an entry of `networks`; password only for a protected one without a saved profile
    function connect(network, password) {
        const label = "Connecting to " + network.ssid + "…";
        const security = String(network.security || "");
        const protectedNetwork = security !== "--" && security.length > 0;
        if (!protectedNetwork) {
            return root.run([root.nmcli, "--wait", "25", "device", "wifi", "connect",
                network.bssid || network.rawSsid, "ifname", root.wifiDevice], label);
        }
        const upper = security.toUpperCase();
        // the password goes in on stdin, never on a command line
        return root.run([Quickshell.shellPath("scripts/network-connect")], label, {
            LC_ALL: "C",
            NETWORK_IFACE: root.wifiDevice,
            NETWORK_SSID: network.rawSsid,
            NETWORK_BSSID: network.bssid,
            NETWORK_KEY_MGMT: upper.indexOf("WPA3") >= 0 && upper.indexOf("WPA2") < 0 ? "sae" : "wpa-psk"
        }, String(password || "") + "\n");
    }

    Component.onCompleted: root.refresh(false)

    Process {
        id: statusProcess
        command: [Quickshell.shellPath("scripts/network-status")]
        stdout: StdioCollector {
            id: statusOutput
        }
        onExited: function(exitCode, exitStatus) {
            root.refreshing = false;
            root.applyStatus(statusOutput.text, exitCode);
        }
    }

    Process {
        id: scanProcess
        stdout: StdioCollector {
            id: scanOutput
        }
        onExited: function(exitCode, exitStatus) {
            root.scanning = false;
            if (exitCode === 0)
                root.networks = root.parseNetworks(scanOutput.text);
            root.scanFinished(exitCode === 0);
        }
    }

    Process {
        id: actionProcess
        stdinEnabled: true
        stdout: StdioCollector {
            id: actionOutput
        }
        stderr: StdioCollector {
            id: actionErrors
        }
        onExited: function(exitCode, exitStatus) {
            root.busy = false;
            const label = root.busyLabel;
            root.actionFinished(exitCode === 0, label, exitCode === 0 ? "" : (actionErrors.text || actionOutput.text));
            Qt.callLater(function() { root.refresh(true); });
        }
    }

    // every NetworkManager change (device, connection, radio, connectivity) prints a line here
    Process {
        id: monitor
        command: [root.nmcli, "monitor"]
        environment: ({ LC_ALL: "C" })
        running: true
        stdout: SplitParser {
            onRead: refreshTimer.restart()
        }
        onExited: monitorRetry.start()
    }

    Timer {
        id: refreshTimer
        interval: 250
        onTriggered: root.refresh(false)
    }

    // nmcli monitor exits when NetworkManager stops; try again, and refresh to show it
    Timer {
        id: monitorRetry
        interval: 5000
        onTriggered: {
            monitor.running = true;
            root.refresh(false);
        }
    }
}
