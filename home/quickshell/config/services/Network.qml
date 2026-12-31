pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.style

// NetworkManager, through nmcli: the one source for the bar, the notch, the panels and the
// settings. The status comes from scripts/network-status and is refreshed on every
// `nmcli monitor` event; the Wi-Fi list is only fetched while a network view is open.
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
    property string wifiUuid: "" // the profile in use
    property string wifiSignal: ""
    property string wifiIp: ""
    property string wifiSpeed: "" // "866 Mbps"
    property string ethernetDevice: ""
    property string ethernetState: "unavailable"
    property string ethernetConnection: ""
    property string ethernetIp: ""
    property string ethernetSpeed: ""
    property string connectivity: "unknown" // full, limited, portal, none, unknown
    // Wi-Fi profiles by SSID: { uuid, autoconnect }
    property var savedNetworks: ({})
    property bool loaded: false // the first status is in

    readonly property bool wifiAvailable: root.wifiDevice.length > 0
    readonly property string wifiSsid: {
        for (const ssid in root.savedNetworks) {
            if (root.wifiUuid.length > 0 && root.savedNetworks[ssid].uuid === root.wifiUuid)
                return ssid;
        }
        return root.wifiConnection;
    }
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
        if (root.wifiConnected)
            return root.signalIcon(Number(root.wifiSignal) || 0);
        if (!root.wifiAvailable)
            return Icons.ethernetOff;
        return root.wifiEnabled ? Icons.networkOff : Icons.wifiOff;
    }

    // Wi-Fi networks in range: { ssid, rawSsid, bssid, signal, band, security, inUse, hidden },
    // in use first, then by signal
    property var networks: []
    property bool scanning: false

    // the nmcli action running now (connect, disconnect, radio…)
    property bool busy: false
    property string busyLabel: ""
    property string connectingTo: "" // the SSID being connected to
    property bool cancelling: false
    property var queued: null // accepted, waiting for a query to finish

    property bool listAfterRefresh: false
    readonly property string nmcli: Quickshell.shellPath("scripts/nmcli")

    signal scanFinished(bool ok)
    // message says what went wrong, ready to show; passwordRefused when that was the password
    signal actionFinished(bool ok, string label, string message, bool passwordRefused)
    // for a short notice on screen
    signal connectionFailed(string ssid, string reason)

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
        const saved = ({});
        const lines = String(output || "").split(/\r?\n/);
        for (let i = 0; i < lines.length; i++) {
            const separator = lines[i].indexOf("|");
            if (separator < 0)
                continue;
            const key = lines[i].substring(0, separator);
            const value = lines[i].substring(separator + 1);
            if (key === "saved") {
                const profile = value.split("\t");
                saved[profile.slice(2).join("\t")] = { uuid: profile[0], autoconnect: profile[1] === "yes" };
            } else {
                values[key] = value;
            }
        }

        if (exitCode !== 0 || values.error) {
            root.available = false;
            root.statusError = values.error || "NetworkManager did not respond. Check whether the service is running.";
            root.wifiEnabled = false;
            root.wifiDevice = "";
            root.wifiState = "unavailable";
            root.wifiConnection = "";
            root.wifiUuid = "";
            root.wifiSignal = "";
            root.wifiIp = "";
            root.wifiSpeed = "";
            root.ethernetDevice = "";
            root.ethernetState = "unavailable";
            root.ethernetConnection = "";
            root.ethernetIp = "";
            root.ethernetSpeed = "";
            root.connectivity = "unknown";
            root.networks = [];
            root.savedNetworks = ({});
            root.listAfterRefresh = false;
            root.loaded = true;
            return;
        }

        root.available = true;
        root.statusError = "";
        root.wifiEnabled = values.wifi_radio === "enabled";
        root.wifiDevice = values.wifi_device || "";
        root.wifiState = values.wifi_state || "unavailable";
        root.wifiConnection = values.wifi_connection || "";
        root.wifiUuid = values.wifi_uuid || "";
        root.wifiSignal = values.wifi_signal || "";
        root.wifiIp = values.wifi_ip || "";
        root.wifiSpeed = root.speedLabel(values.wifi_speed);
        root.ethernetDevice = values.ethernet_device || "";
        root.ethernetState = values.ethernet_state || "unavailable";
        root.ethernetConnection = values.ethernet_connection || "";
        root.ethernetIp = values.ethernet_ip || "";
        root.ethernetSpeed = root.speedLabel(values.ethernet_speed);
        root.connectivity = values.connectivity || "unknown";
        root.savedNetworks = saved;
        root.loaded = true;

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
            "--fields", "IN-USE,BSSID,SSID,SIGNAL,FREQ,SECURITY",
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
            if (fields.length < 6)
                continue;

            const rawSsid = fields[2] || "";
            const hidden = rawSsid.length === 0 || rawSsid === "--";
            const parsedSignal = parseInt(fields[3], 10);
            const entry = {
                ssid: hidden ? "Hidden network" : rawSsid,
                rawSsid: rawSsid,
                bssid: fields[1] || "",
                signal: isNaN(parsedSignal) ? 0 : parsedSignal,
                band: root.bandLabel(fields[4]),
                security: fields.slice(5).join(":") || "--",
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

    // "" when accepted, "busy" while another action runs. An action asked for during a query
    // waits for it: nmcli answers a connection request badly in the middle of a scan
    function run(command, label, environment, input) {
        if (root.busy)
            return "busy";
        root.busyLabel = label;
        root.busy = true;
        root.queued = { command: command, environment: environment || ({ LC_ALL: "C" }), input: input };
        root.startQueued();
        return "";
    }

    function startQueued() {
        if (root.queued === null || statusProcess.running || scanProcess.running)
            return;
        const next = root.queued;
        root.queued = null;
        actionProcess.exec({ command: next.command, environment: next.environment });
        if (next.input !== undefined)
            actionProcess.write(next.input);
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

    // network: an entry of `networks`; the password only for a protected one, when it has no
    // saved profile or the saved password stopped working
    function connect(network, password, autoconnect) {
        const saved = root.savedNetworks[network.rawSsid];
        return root.start(network.rawSsid, {
            NETWORK_UUID: saved ? saved.uuid : "",
            NETWORK_BSSID: network.bssid || "",
            NETWORK_KEY_MGMT: root.keyManagement(network),
            NETWORK_HIDDEN: "no",
            NETWORK_AUTOCONNECT: autoconnect === undefined ? "" : (autoconnect ? "yes" : "no")
        }, password);
    }

    // a network that doesn't announce itself: WPA-Personal with a password, open without one
    function connectHidden(ssid, password) {
        const saved = root.savedNetworks[ssid];
        return root.start(ssid, {
            NETWORK_UUID: saved ? saved.uuid : "",
            NETWORK_BSSID: "",
            NETWORK_KEY_MGMT: String(password || "").length > 0 ? "wpa-psk" : "",
            NETWORK_HIDDEN: "yes",
            NETWORK_AUTOCONNECT: "yes"
        }, password);
    }

    function start(ssid, environment, password) {
        // the password goes in on stdin, never on a command line
        const started = root.run([Quickshell.shellPath("scripts/network-connect")], "Connecting to " + ssid + "…",
            Object.assign({ LC_ALL: "C", NETWORK_IFACE: root.wifiDevice, NETWORK_SSID: ssid }, environment),
            String(password || "") + "\n");
        if (started === "")
            root.connectingTo = ssid;
        return started;
    }

    function cancelConnect() {
        if (root.connectingTo.length === 0)
            return;
        if (root.queued !== null) {
            root.queued = null;
            root.connectingTo = "";
            root.busy = false;
            root.actionFinished(true, root.busyLabel, "", false);
            return;
        }
        root.cancelling = true;
        actionProcess.signal(15);
    }

    function forget(ssid) {
        const saved = root.savedNetworks[ssid];
        if (!saved)
            return "busy";
        return root.run([root.nmcli, "connection", "delete", "uuid", saved.uuid], "Forgetting " + ssid + "…");
    }

    function setAutoconnect(ssid, enabled) {
        const saved = root.savedNetworks[ssid];
        if (!saved)
            return "busy";
        return root.run([root.nmcli, "connection", "modify", "uuid", saved.uuid,
            "connection.autoconnect", enabled ? "yes" : "no"], "Saving " + ssid + "…");
    }

    // --- describing networks -----------------------------------------------------------------

    function isProtected(network) {
        const security = String(network.security || "");
        return security.length > 0 && security !== "--";
    }

    function isSaved(network) {
        return root.savedNetworks[network.rawSsid] !== undefined;
    }

    // WEP and 802.1X need more than a password
    function isSupported(network) {
        return !/802\.?1X|EAP|WEP/i.test(String(network.security || ""));
    }

    function keyManagement(network) {
        if (!root.isProtected(network))
            return "";
        const upper = String(network.security).toUpperCase();
        return upper.indexOf("WPA3") >= 0 && upper.indexOf("WPA2") < 0 ? "sae" : "wpa-psk";
    }

    function bandLabel(frequency) {
        const megahertz = parseInt(frequency, 10);
        if (isNaN(megahertz))
            return "";
        if (megahertz < 3000)
            return "2.4 GHz";
        return megahertz < 5925 ? "5 GHz" : "6 GHz";
    }

    // "1000 Mb/s" -> "1 Gbps"; nmcli says "unknown" when there's no link
    function speedLabel(text) {
        const megabits = parseInt(text, 10);
        if (isNaN(megabits) || megabits <= 0)
            return "";
        return megabits >= 1000 ? megabits / 1000 + " Gbps" : megabits + " Mbps";
    }

    function signalIcon(signal) {
        if (signal >= 75)
            return Icons.wifi4;
        if (signal >= 50)
            return Icons.wifi3;
        return signal >= 25 ? Icons.wifi2 : Icons.wifi1;
    }

    // one line about how the machine is online, for tiles and tooltips
    readonly property string summary: {
        if (!root.available)
            return "Unavailable";
        if (root.busy && root.connectingTo.length > 0)
            return "Connecting…";
        if (root.kind === "ethernet")
            return "Cable connected";
        if (root.wifiConnected)
            return root.wifiSsid;
        if (root.wifiAvailable && !root.wifiEnabled)
            return "Off";
        return "Not connected";
    }

    // the notice that the internet itself is missing; empty when it's there or unknown
    readonly property string connectivityProblem: {
        if (!root.connected)
            return "";
        switch (root.connectivity) {
        case "limited": return "limited internet access";
        case "portal": return "sign-in page required";
        case "none": return "no internet access";
        }
        return "";
    }

    // nmcli's error text as something to read
    function explain(output, connecting) {
        const details = String(output || "").trim();
        const lower = details.toLowerCase();
        if (root.passwordWasRefused(lower))
            return "Wrong password. Check it and try again.";
        if (lower.indexOf("not authorized") >= 0 || lower.indexOf("permission denied") >= 0)
            return "Not allowed by the system's permissions.";
        if (lower.indexOf("no network with ssid") >= 0 || lower.indexOf("network could not be found") >= 0)
            return "Network not found.";
        if (lower.indexOf("no suitable device") >= 0)
            return "The Wi-Fi adapter is unavailable.";
        if (connecting && (lower.indexOf("timeout") >= 0 || lower.indexOf("timed out") >= 0))
            return "The network took too long to answer.";
        if (details.length === 0)
            return "It didn't work. Check NetworkManager.";
        const line = details.split(/\r?\n/)[0].replace(/^Error: /, "");
        return line.length > 150 ? line.substring(0, 147) + "…" : line;
    }

    function passwordWasRefused(output) {
        return /secrets were required|no agents were available|802-11-wireless-security\.psk/i.test(output);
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
            Qt.callLater(root.startQueued);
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
            Qt.callLater(root.startQueued);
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
            const connecting = root.connectingTo;
            const cancelled = root.cancelling;
            root.connectingTo = "";
            root.cancelling = false;
            const output = exitCode === 0 ? "" : (actionErrors.text || actionOutput.text);
            const refused = connecting.length > 0 && root.passwordWasRefused(output);
            const message = exitCode === 0 || cancelled ? "" : root.explain(output, connecting.length > 0);
            root.actionFinished(exitCode === 0 || cancelled, root.busyLabel, message, refused);
            if (connecting.length > 0 && message.length > 0)
                root.connectionFailed(connecting, refused ? "Wrong password" : "Not connected");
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
