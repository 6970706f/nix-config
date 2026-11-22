pragma Singleton

import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import QtQuick
import qs.style

// BlueZ for the whole shell: the adapter in use, its devices and the operation running on
// them (power, scan, connect, pair, forget), shared by the bar, the control center tiles and
// every screen's Bluetooth page. Named so it doesn't clash with Quickshell.Bluetooth's own
// `Bluetooth` singleton.
//
// Actions report progress in statusMessage/errorMessage, which the page shows; watchdogs follow
// BlueZ until the operation settles. Pairing runs scripts/bluetooth-agent only while it lasts.
Singleton {
    id: root

    // the adapter picked on the page (selectNextAdapter); otherwise BlueZ's default
    property string selectedAdapterId: ""
    property string statusMessage: ""
    property string errorMessage: ""

    property bool busy: false
    property string busyAddress: ""
    property string busyAction: ""
    // BlueZ reported the connect attempt (state Connecting), so falling back to
    // Disconnected means it failed
    property bool connectAttemptObserved: false
    property bool pairCommandStarted: false
    property bool pairingObserved: false
    property double pairStartedAt: 0
    property double operationStartedAt: 0
    property double connectionObservedAt: 0
    property bool connectionWasObserved: false

    property bool powerPending: false
    property bool powerTargetEnabled: false
    property double powerStartedAt: 0

    // the running scan was started here (startScan), so it's ours to stop
    property bool scanOwned: false

    // pending request from scripts/bluetooth-agent ({ id, type, address, code?, uuid? }), what
    // has been typed for it, and a code the device asked us to show while it is typed on the
    // device itself
    property var agentRequest: null
    property string agentInput: ""
    property string agentDisplayCode: ""

    readonly property var adapters: Bluetooth.adapters.values
    readonly property var adapter: {
        const adapters = root.adapters;
        if (!adapters || adapters.length === 0)
            return null;

        if (root.selectedAdapterId.length > 0) {
            for (let i = 0; i < adapters.length; i++) {
                if (adapters[i] && adapters[i].adapterId === root.selectedAdapterId)
                    return adapters[i];
            }
        }

        const defaultAdapter = Bluetooth.defaultAdapter;
        if (defaultAdapter) {
            for (let j = 0; j < adapters.length; j++) {
                if (adapters[j] === defaultAdapter)
                    return defaultAdapter;
            }
        }

        return adapters[0];
    }

    readonly property bool enabled: !!root.adapter && root.adapter.enabled
    // UNAVAILABLE, WORKING, ON or OFF
    readonly property string adapterStatus: currentAdapterStatus()
    readonly property var pairedDevices: devicesForTab(true)
    readonly property var availableDevices: devicesForTab(false)
    readonly property var connectedDevices: root.enabled
        ? root.adapter.devices.values.filter(function(device) {
            return device.connected;
        })
        : []
    readonly property bool connected: root.connectedDevices.length > 0

    // finishDeviceAction ran: the operation is over, successfully or not
    signal operationFinished(bool ok, string action)
    // a pairing went through (the page switches to its paired devices)
    signal paired()

    function currentAdapterStatus() {
        if (!root.adapter)
            return "UNAVAILABLE";

        const stateName = String(BluetoothAdapterState.toString(root.adapter.state)).toLowerCase();
        if (stateName.indexOf("blocked") >= 0)
            return "UNAVAILABLE";
        if (stateName.indexOf("enabling") >= 0 || stateName.indexOf("disabling") >= 0)
            return "WORKING";

        return root.adapter.enabled ? "ON" : "OFF";
    }

    function normalizedDeviceName(device) {
        return root.deviceName(device).toLowerCase().replace(/[^a-z0-9]/g, "");
    }

    function hasKnownDeviceWithSameName(device, source) {
        const candidateName = root.normalizedDeviceName(device);
        if (!candidateName)
            return false;

        for (let i = 0; i < source.length; i++) {
            const other = source[i];
            if (!other || other.address === device.address)
                continue;

            const otherName = root.normalizedDeviceName(other);
            const known = !!(other.paired || other.bonded || other.connected);
            if (known && otherName === candidateName)
                return true;
        }
        return false;
    }

    function devicesForTab(pairedOnly) {
        const adapter = root.adapter;
        if (!adapter || !adapter.devices)
            return [];

        const source = adapter.devices.values || [];
        const result = [];
        for (let i = 0; i < source.length; i++) {
            const device = source[i];
            if (!device)
                continue;

            const isPaired = !!(device.paired || device.bonded);
            if (pairedOnly) {
                if (isPaired)
                    result.push(device);
            } else if (!isPaired && !root.hasKnownDeviceWithSameName(device, source)) {
                result.push(device);
            }
        }

        result.sort(function(a, b) {
            if (pairedOnly && !!a.connected !== !!b.connected)
                return a.connected ? -1 : 1;
            return root.deviceName(a).localeCompare(root.deviceName(b));
        });
        return result;
    }

    function deviceName(device) {
        if (!device)
            return "Unknown device";
        return String(device.name || device.deviceName || "Unknown device");
    }

    function deviceTypeLabel(device) {
        const icon = device && device.icon ? String(device.icon).toLowerCase() : "";
        if (icon.indexOf("headset") >= 0 || icon.indexOf("headphone") >= 0
                || icon.indexOf("audio") >= 0 || icon.indexOf("speaker") >= 0)
            return "AUDIO";
        if (icon.indexOf("keyboard") >= 0)
            return "KEYBOARD";
        if (icon.indexOf("mouse") >= 0 || icon.indexOf("touchpad") >= 0)
            return "MOUSE";
        if (icon.indexOf("game") >= 0 || icon.indexOf("joystick") >= 0 || icon.indexOf("controller") >= 0)
            return "CONTROLLER";
        if (icon.indexOf("phone") >= 0)
            return "PHONE";
        if (icon.indexOf("computer") >= 0 || icon.indexOf("laptop") >= 0)
            return "COMPUTER";
        return "BLUETOOTH DEVICE";
    }

    // "AUDIO" -> "Audio"
    function prettyType(device) {
        const type = root.deviceTypeLabel(device);
        return type.charAt(0) + type.slice(1).toLowerCase();
    }

    function deviceGlyph(device) {
        const type = root.deviceTypeLabel(device);
        if (type === "AUDIO")
            return Icons.headphones;
        if (type === "KEYBOARD")
            return Icons.keyboard;
        if (type === "MOUSE")
            return Icons.mouse;
        if (type === "CONTROLLER")
            return Icons.gamepad;
        if (type === "PHONE")
            return Icons.phone;
        if (type === "COMPUTER")
            return Icons.monitor;
        return Icons.bluetooth;
    }

    function findDevice(address) {
        if (!root.adapter || !root.adapter.devices)
            return null;

        const devices = root.adapter.devices.values || [];
        for (let i = 0; i < devices.length; i++) {
            if (devices[i] && devices[i].address === address)
                return devices[i];
        }
        return null;
    }

    function clearMessages() {
        root.errorMessage = "";
        root.statusMessage = "";
    }

    // the page was hidden: nobody can answer a pairing request there, and a scan it started
    // shouldn't keep running
    function release() {
        if (root.agentRequest)
            root.answerAgent(false);
        root.stopOwnedScan();
        scanTimeout.stop();
        scanStartTimeout.stop();
    }

    function stopOwnedScan() {
        if (!root.scanOwned)
            return;
        if (root.adapter && root.adapter.discovering)
            root.adapter.discovering = false;
        root.scanOwned = false;
        scanTimeout.stop();
        scanStartTimeout.stop();
    }

    function handleAgentEvent(data) {
        let event;
        try {
            event = JSON.parse(String(data || ""));
        } catch (error) {
            return;
        }

        if (event.event === "ready") {
            pairAgentTimeout.stop();
            const device = root.findDevice(root.busyAddress);
            if (!root.busy || root.busyAction !== "pair" || !device)
                return;
            root.pairCommandStarted = true;
            root.pairStartedAt = Date.now();
            device.pair();
        } else if (event.event === "request") {
            root.agentInput = "";
            root.agentRequest = event;
        } else if (event.event === "display") {
            root.agentDisplayCode = String(event.code || "");
        } else if (event.event === "cancel" || event.event === "release") {
            root.agentRequest = null;
            root.agentDisplayCode = "";
        } else if (event.event === "error" && root.busy && root.busyAction === "pair") {
            root.finishDeviceAction(false,
                "Could not register the pairing agent: " + String(event.message || "").slice(0, 120));
        }
    }

    // answers the pending request with agentInput; "" when sent, otherwise why not (also in
    // errorMessage)
    function answerAgent(accept) {
        const request = root.agentRequest;
        if (!request)
            return "";

        let value = "";
        if (accept && (request.type === "pin" || request.type === "passkey")) {
            value = root.agentInput.trim();
            const valid = request.type === "pin"
                ? /^[\x21-\x7e]{1,16}$/.test(value)
                : /^[0-9]{1,6}$/.test(value);
            if (!valid) {
                root.errorMessage = request.type === "pin"
                    ? "Enter the PIN (1-16 characters) from the device or its manual."
                    : "Enter the 6-digit passkey shown on the device.";
                return root.errorMessage;
            }
        }

        if (pairingAgent.running)
            pairingAgent.write(JSON.stringify({ id: request.id, accept: accept, value: value }) + "\n");
        root.errorMessage = "";
        root.agentRequest = null;
        root.agentInput = "";
        return "";
    }

    // cycles through the adapters when there's more than one
    function selectNextAdapter() {
        if (root.adapters.length < 2 || root.busy || root.powerPending)
            return;

        root.stopOwnedScan();

        let currentIndex = -1;
        for (let i = 0; i < root.adapters.length; i++) {
            if (root.adapters[i] === root.adapter) {
                currentIndex = i;
                break;
            }
        }
        const nextIndex = (currentIndex + 1) % root.adapters.length;
        root.selectedAdapterId = root.adapters[nextIndex].adapterId;
        root.statusMessage = "Using adapter " + root.adapters[nextIndex].adapterId + ".";
        root.errorMessage = "";
    }

    function togglePower() {
        if (!root.adapter || root.powerPending || root.busy)
            return;

        root.errorMessage = "";
        root.powerTargetEnabled = !root.adapter.enabled;
        root.powerStartedAt = Date.now();
        root.powerPending = true;
        root.statusMessage = root.powerTargetEnabled ? "Enabling Bluetooth..." : "Disabling Bluetooth...";

        root.stopOwnedScan();

        try {
            root.adapter.enabled = root.powerTargetEnabled;
        } catch (error) {
            root.powerPending = false;
            root.errorMessage = "Could not change Bluetooth power. Check BlueZ and permissions.";
            root.statusMessage = "";
        }
    }

    function checkPowerOperation() {
        if (!root.powerPending)
            return;

        if (!root.adapter) {
            root.powerPending = false;
            root.errorMessage = "Bluetooth adapter is no longer available.";
            root.statusMessage = "";
            return;
        }

        if (root.adapter.enabled === root.powerTargetEnabled
                && root.adapterStatus !== "WORKING") {
            root.powerPending = false;
            root.statusMessage = root.powerTargetEnabled ? "Bluetooth enabled." : "Bluetooth disabled.";
            return;
        }

        if (Date.now() - root.powerStartedAt > 10000) {
            root.powerPending = false;
            root.errorMessage = "Bluetooth power change timed out. Check BlueZ and permissions.";
            root.statusMessage = "";
        }
    }

    function startScan() {
        if (!root.adapter || !root.adapter.enabled || root.powerPending || root.busy)
            return;

        root.errorMessage = "";

        if (root.adapter.discovering) {
            root.statusMessage = "A Bluetooth scan is already running.";
            return;
        }

        try {
            root.scanOwned = true;
            root.adapter.discovering = true;
            root.statusMessage = "Scanning for Bluetooth devices...";
            scanStartTimeout.restart();
            scanTimeout.restart();
        } catch (error) {
            root.scanOwned = false;
            root.errorMessage = "Could not start scanning. Check the BlueZ service and permissions.";
            root.statusMessage = "";
        }
    }

    function confirmScanStarted() {
        if (root.scanOwned && root.adapter && !root.adapter.discovering) {
            root.scanOwned = false;
            scanTimeout.stop();
            root.errorMessage = "Could not start scanning. Check the BlueZ service and permissions.";
            root.statusMessage = "";
        }
    }

    function finishScan() {
        if (!root.scanOwned)
            return;

        if (root.adapter && root.adapter.discovering)
            root.adapter.discovering = false;

        root.scanOwned = false;
        scanStartTimeout.stop();
        root.statusMessage = "Scan complete.";
    }

    // action: connect, disconnect, pair or forget. "" when it started (or nothing to do),
    // "not paired" when connect was asked of a device that has to be paired first
    function runDeviceAction(device, action) {
        if (!device || root.busy || root.powerPending)
            return "";
        if (!root.adapter || (!root.adapter.enabled && action !== "forget")) {
            root.errorMessage = "Enable Bluetooth before managing this device.";
            return "";
        }

        root.errorMessage = "";
        root.busy = true;
        root.busyAddress = device.address;
        root.busyAction = action;
        root.operationStartedAt = Date.now();
        root.connectionObservedAt = 0;
        root.connectionWasObserved = false;
        root.connectAttemptObserved = false;

        if (action === "connect" && !device.paired && !device.bonded) {
            root.busy = false;
            root.busyAddress = "";
            root.busyAction = "";
            root.errorMessage = "Device is not paired. Use PAIR first.";
            root.statusMessage = "";
            return "not paired";
        }

        if (action === "connect")
            root.statusMessage = "Connecting to " + root.deviceName(device) + "...";
        else if (action === "disconnect")
            root.statusMessage = "Disconnecting " + root.deviceName(device) + "...";
        else if (action === "pair")
            root.statusMessage = "Pairing " + root.deviceName(device) + "...";
        else if (action === "forget")
            root.statusMessage = "Removing " + root.deviceName(device) + "...";

        try {
            if (action === "connect") {
                if (device.blocked)
                    device.blocked = false;
                // trusted, so the device can reconnect on its own later (what `bluetoothctl
                // trust` did); the watchdog then follows the connection state
                if (!device.trusted)
                    device.trusted = true;
                device.connect();
            } else if (action === "disconnect") {
                device.disconnect();
            } else if (action === "pair") {
                if (device.blocked)
                    device.blocked = false;
                root.pairCommandStarted = false;
                root.pairingObserved = false;
                root.agentRequest = null;
                root.agentDisplayCode = "";
                // pairing starts once the agent reports "ready" (handleAgentEvent)
                pairingAgent.running = true;
                pairAgentTimeout.restart();
            } else if (action === "forget") {
                device.forget();
            }
        } catch (error) {
            root.finishDeviceAction(false, "Bluetooth operation failed. Check the BlueZ service and permissions.");
        }
        return "";
    }

    function checkDeviceOperation() {
        if (!root.busy)
            return;

        const device = root.findDevice(root.busyAddress);
        if (root.busyAction === "forget") {
            if (!device || (!device.paired && !device.bonded)) {
                root.finishDeviceAction(true, "Device forgotten.");
                return;
            }
        } else if (!device) {
            root.finishDeviceAction(false, "Device disappeared during the operation.");
            return;
        } else if (root.busyAction === "connect") {
            if (device.connected) {
                if (root.connectionObservedAt === 0) {
                    root.connectionObservedAt = Date.now();
                    root.connectionWasObserved = true;
                }
                if (Date.now() - root.connectionObservedAt >= 2000) {
                    root.finishDeviceAction(true, "Device connected.");
                    return;
                }
            } else if (root.connectionWasObserved) {
                root.finishDeviceAction(false,
                    "Connection dropped before it stabilized. Pair the device and try again nearby.");
                return;
            } else if (device.state === BluetoothDeviceState.Connecting) {
                root.connectAttemptObserved = true;
            } else if (root.connectAttemptObserved && device.state === BluetoothDeviceState.Disconnected) {
                root.finishDeviceAction(false,
                    "Connection failed. Ensure the device is on, nearby, paired, and not connected to another host.");
                return;
            }
        } else if (root.busyAction === "disconnect" && !device.connected) {
            root.finishDeviceAction(true, "Device disconnected.");
            return;
        } else if (root.busyAction === "pair") {
            if (device.paired || device.bonded) {
                if (root.connectionObservedAt === 0)
                    root.connectionObservedAt = Date.now();

                if (Date.now() - root.connectionObservedAt >= 2000) {
                    root.paired();
                    root.finishDeviceAction(true, "Device paired.");
                    return;
                }
            } else {
                root.connectionObservedAt = 0;
                if (device.pairing)
                    root.pairingObserved = true;
                // BlueZ clears "pairing" when the attempt ends; a rejected or failed
                // attempt ends without "paired"
                else if (root.pairCommandStarted && !root.agentRequest
                        && (root.pairingObserved || Date.now() - root.pairStartedAt > 5000)) {
                    root.finishDeviceAction(false,
                        "Pairing failed or was rejected. Keep " + root.deviceName(device)
                            + " in pairing mode and try again nearby.");
                    return;
                }
            }
        }

        const timeout = root.busyAction === "pair" ? 60000 : 20000;
        if (Date.now() - root.operationStartedAt > timeout) {
            if (root.busyAction === "pair" && device && device.pairing) {
                try {
                    device.cancelPair();
                } catch (error) {
                }
            }

            if (root.busyAction === "pair")
                root.finishDeviceAction(false, "Pairing timed out. Keep the device in pairing mode and try again nearby.");
            else if (root.busyAction === "forget")
                root.finishDeviceAction(false, "Could not remove pairing. Check the BlueZ service and permissions.");
            else
                root.finishDeviceAction(false, "The device operation timed out. Check that the device is available.");
        }
    }

    function finishDeviceAction(success, message) {
        const action = root.busyAction;
        root.busy = false;
        root.busyAddress = "";
        root.busyAction = "";
        root.connectAttemptObserved = false;
        root.pairCommandStarted = false;
        root.pairingObserved = false;
        root.agentRequest = null;
        root.agentInput = "";
        root.agentDisplayCode = "";
        pairAgentTimeout.stop();
        // the agent only lives for one pairing; BlueZ drops it when the process exits
        if (pairingAgent.running)
            pairingAgent.running = false;
        root.connectionObservedAt = 0;
        root.connectionWasObserved = false;
        if (success) {
            root.errorMessage = "";
            root.statusMessage = message;
        } else {
            root.errorMessage = message;
            root.statusMessage = "";
        }
        root.operationFinished(success, action);
    }

    // device: the one being paired; null when it's gone, which just ends the operation
    function cancelPairing(device) {
        if (!device) {
            root.finishDeviceAction(true, "Pairing cancelled.");
            return;
        }

        try {
            device.cancelPair();
        } catch (error) {
        }

        if (root.busy && root.busyAddress === device.address && root.busyAction === "pair")
            root.finishDeviceAction(true, "Pairing cancellation requested.");
        else
            root.statusMessage = "Pairing cancellation requested.";
    }

    Connections {
        target: root.adapter
        ignoreUnknownSignals: true

        function onDiscoveringChanged() {
            if (root.scanOwned && root.adapter && !root.adapter.discovering) {
                root.scanOwned = false;
                scanTimeout.stop();
                scanStartTimeout.stop();
                if (root.statusMessage === "Scanning for Bluetooth devices...")
                    root.statusMessage = "Scan complete.";
            }
        }

        function onEnabledChanged() {
            if (root.adapter && !root.adapter.enabled && root.scanOwned) {
                root.scanOwned = false;
                scanTimeout.stop();
                scanStartTimeout.stop();
                root.statusMessage = "Bluetooth disabled.";
            }
        }
    }

    Process {
        id: pairingAgent
        command: [Quickshell.shellPath("scripts/bluetooth-agent")]
        stdinEnabled: true

        stdout: SplitParser {
            onRead: data => root.handleAgentEvent(data)
        }
        stderr: SplitParser {
            onRead: data => console.warn("bluetooth-agent:", data)
        }

        onExited: (exitCode, exitStatus) => {
            pairAgentTimeout.stop();
            root.agentRequest = null;
            root.agentDisplayCode = "";
            if (!root.busy || root.busyAction !== "pair")
                return;

            const device = root.findDevice(root.busyAddress);
            if (device && (device.paired || device.bonded))
                return;

            root.finishDeviceAction(false,
                "The pairing agent stopped before the device was paired. Try again.");
        }
    }

    // never pair without our agent: if it can't register, give up instead
    Timer {
        id: pairAgentTimeout
        interval: 5000
        repeat: false
        onTriggered: {
            if (root.busy && root.busyAction === "pair" && !root.pairCommandStarted)
                root.finishDeviceAction(false,
                    "The pairing agent did not start. Check that the BlueZ service is running.");
        }
    }

    Timer {
        id: operationWatchdog
        interval: 250
        repeat: true
        running: root.busy
        onTriggered: root.checkDeviceOperation()
    }

    Timer {
        id: powerWatchdog
        interval: 250
        repeat: true
        running: root.powerPending
        onTriggered: root.checkPowerOperation()
    }

    Timer {
        id: scanTimeout
        interval: 15000
        repeat: false
        onTriggered: root.finishScan()
    }

    Timer {
        id: scanStartTimeout
        interval: 2000
        repeat: false
        onTriggered: root.confirmScanStarted()
    }
}
