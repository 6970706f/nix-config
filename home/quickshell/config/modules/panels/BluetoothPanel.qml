import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import qs.components
import qs.style

PanelPage {
    id: root

    property string activeTab: "paired"
    property string selectedAdapterId: ""
    property string statusMessage: ""
    property string errorMessage: ""

    property bool busy: false
    property string busyAddress: ""
    property string busyAction: ""
    property string connectionCommandStage: ""
    property bool pairCommandStarted: false
    property bool pairingObserved: false
    property double pairStartedAt: 0
    property double operationStartedAt: 0
    property double connectionObservedAt: 0
    property bool connectionWasObserved: false

    property bool powerPending: false
    property bool powerTargetEnabled: false
    property double powerStartedAt: 0

    property bool scanOwnedByPanel: false
    property string confirmForgetAddress: ""

    // pending request from scripts/bluetooth-agent ({ id, type, address, code?, uuid? }),
    // and a code the device asked us to show while it is typed on the device itself
    property var agentRequest: null
    property string agentInput: ""
    property string agentDisplayCode: ""

    readonly property var adapterList: Bluetooth.adapters.values
    readonly property var activeAdapter: {
        const adapters = root.adapterList;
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

    readonly property string adapterStatus: currentAdapterStatus()
    readonly property var pairedDevices: devicesForTab(true)
    readonly property var availableDevices: devicesForTab(false)

    implicitHeight: 430

    onVisibleChanged: {
        root.confirmForgetAddress = "";
        if (root.visible) {
            root.errorMessage = "";
            root.statusMessage = "";
        } else {
            // nobody can answer a pairing request on a hidden panel
            if (root.agentRequest)
                root.answerAgent(false);
            if (root.scanOwnedByPanel) {
                if (root.activeAdapter && root.activeAdapter.discovering)
                    root.activeAdapter.discovering = false;
                root.scanOwnedByPanel = false;
            }
            scanTimeout.stop();
            scanStartTimeout.stop();
        }
    }

    function currentAdapterStatus() {
        if (!root.activeAdapter)
            return "UNAVAILABLE";

        const stateName = String(BluetoothAdapterState.toString(root.activeAdapter.state)).toLowerCase();
        if (stateName.indexOf("blocked") >= 0)
            return "UNAVAILABLE";
        if (stateName.indexOf("enabling") >= 0 || stateName.indexOf("disabling") >= 0)
            return "WORKING";

        return root.activeAdapter.enabled ? "ON" : "OFF";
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
        const adapter = root.activeAdapter;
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
        if (!root.activeAdapter || !root.activeAdapter.devices)
            return null;

        const devices = root.activeAdapter.devices.values || [];
        for (let i = 0; i < devices.length; i++) {
            if (devices[i] && devices[i].address === address)
                return devices[i];
        }
        return null;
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

    function answerAgent(accept) {
        const request = root.agentRequest;
        if (!request)
            return;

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
                return;
            }
        }

        if (pairingAgent.running)
            pairingAgent.write(JSON.stringify({ id: request.id, accept: accept, value: value }) + "\n");
        root.errorMessage = "";
        root.agentRequest = null;
        root.agentInput = "";
    }

    function agentTitle() {
        const request = root.agentRequest;
        if (!request)
            return "Type this code on the device";
        switch (request.type) {
        case "confirm": return "Confirm passkey";
        case "pin": return "Enter PIN";
        case "passkey": return "Enter passkey";
        case "authorize": return "Allow pairing?";
        case "service": return "Allow service?";
        }
        return "Pairing request";
    }

    function agentHint() {
        const request = root.agentRequest;
        if (!request)
            return "Then press Enter on the device.";
        switch (request.type) {
        case "confirm": return "Only confirm if the device shows the same code.";
        case "pin": return "Use the PIN shown on the device or in its manual.";
        case "passkey": return "Type the code shown on the device.";
        case "authorize": return "The device asked to pair without a code.";
        case "service": return "Service " + String(request.uuid || "");
        }
        return "";
    }

    function agentDeviceLabel() {
        const address = root.agentRequest ? root.agentRequest.address : root.busyAddress;
        const device = root.findDevice(address);
        return device ? root.deviceName(device) + "  ·  " + address : String(address || "");
    }

    function switchAdapter() {
        if (root.adapterList.length < 2 || root.busy || root.powerPending)
            return;

        if (root.scanOwnedByPanel) {
            if (root.activeAdapter && root.activeAdapter.discovering)
                root.activeAdapter.discovering = false;
            root.scanOwnedByPanel = false;
            scanTimeout.stop();
            scanStartTimeout.stop();
        }

        let currentIndex = -1;
        for (let i = 0; i < root.adapterList.length; i++) {
            if (root.adapterList[i] === root.activeAdapter) {
                currentIndex = i;
                break;
            }
        }
        const nextIndex = (currentIndex + 1) % root.adapterList.length;
        root.selectedAdapterId = root.adapterList[nextIndex].adapterId;
        root.confirmForgetAddress = "";
        root.statusMessage = "Using adapter " + root.adapterList[nextIndex].adapterId + ".";
        root.errorMessage = "";
    }

    function togglePower() {
        if (!root.activeAdapter || root.powerPending || root.busy)
            return;

        root.errorMessage = "";
        root.confirmForgetAddress = "";
        root.powerTargetEnabled = !root.activeAdapter.enabled;
        root.powerStartedAt = Date.now();
        root.powerPending = true;
        root.statusMessage = root.powerTargetEnabled ? "Enabling Bluetooth..." : "Disabling Bluetooth...";

        if (root.scanOwnedByPanel) {
            if (root.activeAdapter && root.activeAdapter.discovering)
                root.activeAdapter.discovering = false;
            root.scanOwnedByPanel = false;
            scanTimeout.stop();
            scanStartTimeout.stop();
        }

        try {
            root.activeAdapter.enabled = root.powerTargetEnabled;
        } catch (error) {
            root.powerPending = false;
            root.errorMessage = "Could not change Bluetooth power. Check BlueZ and permissions.";
            root.statusMessage = "";
        }
    }

    function checkPowerOperation() {
        if (!root.powerPending)
            return;

        if (!root.activeAdapter) {
            root.powerPending = false;
            root.errorMessage = "Bluetooth adapter is no longer available.";
            root.statusMessage = "";
            return;
        }

        if (root.activeAdapter.enabled === root.powerTargetEnabled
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
        if (!root.activeAdapter || !root.activeAdapter.enabled || root.powerPending || root.busy)
            return;

        root.errorMessage = "";
        root.confirmForgetAddress = "";

        if (root.activeAdapter.discovering) {
            root.statusMessage = "A Bluetooth scan is already running.";
            return;
        }

        try {
            root.scanOwnedByPanel = true;
            root.activeAdapter.discovering = true;
            root.statusMessage = "Scanning for Bluetooth devices...";
            scanStartTimeout.restart();
            scanTimeout.restart();
        } catch (error) {
            root.scanOwnedByPanel = false;
            root.errorMessage = "Could not start scanning. Check the BlueZ service and permissions.";
            root.statusMessage = "";
        }
    }

    function confirmScanStarted() {
        if (root.scanOwnedByPanel && root.activeAdapter && !root.activeAdapter.discovering) {
            root.scanOwnedByPanel = false;
            scanTimeout.stop();
            root.errorMessage = "Could not start scanning. Check the BlueZ service and permissions.";
            root.statusMessage = "";
        }
    }

    function finishScan() {
        if (!root.scanOwnedByPanel)
            return;

        if (root.activeAdapter && root.activeAdapter.discovering)
            root.activeAdapter.discovering = false;

        root.scanOwnedByPanel = false;
        scanStartTimeout.stop();
        root.statusMessage = "Scan complete.";
    }

    function runDeviceAction(device, action) {
        if (!device || root.busy || root.powerPending)
            return;
        if (!root.activeAdapter || (!root.activeAdapter.enabled && action !== "forget")) {
            root.errorMessage = "Enable Bluetooth before managing this device.";
            return;
        }

        root.errorMessage = "";
        root.confirmForgetAddress = "";
        root.busy = true;
        root.busyAddress = device.address;
        root.busyAction = action;
        root.operationStartedAt = Date.now();
        root.connectionObservedAt = 0;
        root.connectionWasObserved = false;

        if (action === "connect" && !device.paired && !device.bonded) {
            root.busy = false;
            root.busyAddress = "";
            root.busyAction = "";
            root.errorMessage = "Device is not paired. Use PAIR first.";
            root.statusMessage = "";
            root.activeTab = "available";
            return;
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
                root.connectionCommandStage = "trust";
                connectionCommand.exec([
                    Quickshell.shellPath("scripts/bluetoothctl"),
                    "trust",
                    device.address
                ]);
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
            root.connectionCommandStage = "";
            root.finishDeviceAction(false, "Bluetooth operation failed. Check the BlueZ service and permissions.");
        }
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
            }
        } else if (root.busyAction === "disconnect" && !device.connected) {
            root.finishDeviceAction(true, "Device disconnected.");
            return;
        } else if (root.busyAction === "pair") {
            if (device.paired || device.bonded) {
                if (root.connectionObservedAt === 0)
                    root.connectionObservedAt = Date.now();

                if (Date.now() - root.connectionObservedAt >= 2000) {
                    root.activeTab = "paired";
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
        root.busy = false;
        root.busyAddress = "";
        root.busyAction = "";
        root.connectionCommandStage = "";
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
            root.confirmForgetAddress = "";
        } else {
            root.errorMessage = message;
            root.statusMessage = "";
        }
    }

    function cancelPairing(device) {
        if (!device)
            return;

        try {
            device.cancelPair();
        } catch (error) {
        }

        if (root.busy && root.busyAddress === device.address && root.busyAction === "pair")
            root.finishDeviceAction(true, "Pairing cancellation requested.");
        else
            root.statusMessage = "Pairing cancellation requested.";
    }

    function requestForget(device) {
        if (!device || root.busy || root.powerPending)
            return;
        root.errorMessage = "";
        root.confirmForgetAddress = device.address;
        root.statusMessage = "";
    }

    Connections {
        target: root.activeAdapter
        ignoreUnknownSignals: true

        function onDiscoveringChanged() {
            if (root.scanOwnedByPanel && root.activeAdapter && !root.activeAdapter.discovering) {
                root.scanOwnedByPanel = false;
                scanTimeout.stop();
                scanStartTimeout.stop();
                if (root.statusMessage === "Scanning for Bluetooth devices...")
                    root.statusMessage = "Scan complete.";
            }
        }

        function onEnabledChanged() {
            if (root.activeAdapter && !root.activeAdapter.enabled && root.scanOwnedByPanel) {
                root.scanOwnedByPanel = false;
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

    Process {
        id: connectionCommand
        command: []

        onExited: (exitCode, exitStatus) => {
            if (!root.busy)
                return;

            if (root.connectionCommandStage === "trust") {
                root.connectionCommandStage = "connect";
                connectionCommand.exec([
                    Quickshell.shellPath("scripts/bluetoothctl"),
                    "connect",
                    root.busyAddress
                ]);
                return;
            }

            if (root.connectionCommandStage === "connect") {
                root.connectionCommandStage = "";
                if (exitCode !== 0) {
                    root.finishDeviceAction(false,
                        "Connection failed. Ensure the device is on, nearby, paired, and not connected to another host.");
                }
            }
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

    function prettyType(device) {
        const type = root.deviceTypeLabel(device);
        return type.charAt(0) + type.slice(1).toLowerCase();
    }

    readonly property bool adapterOn: !!root.activeAdapter && root.activeAdapter.enabled

    PanelSurface {
        id: outerBorder
        window: root
        accent: Theme.accent

        Column {
            id: contentColumn
            anchors.fill: parent
            spacing: 10

            PanelHeader {
                showBack: true
                onBackClicked: root.backRequested()
                glyph: root.adapterOn ? Icons.bluetooth : Icons.bluetoothOff
                accent: Theme.accent
                title: "Bluetooth"
                subtitle: root.errorMessage.length > 0
                    ? root.errorMessage
                    : (root.statusMessage.length > 0
                        ? root.statusMessage
                        : (root.adapterStatus === "UNAVAILABLE"
                            ? "Bluetooth service unavailable."
                            : (root.adapterStatus === "OFF"
                                ? "Bluetooth is disabled."
                                : "Bluetooth ready.")))

                SoftSwitch {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: root.powerPending ? root.powerTargetEnabled : root.adapterOn
                    enabled: !!root.activeAdapter && !root.busy && !root.powerPending
                    onClicked: root.togglePower()
                }
            }

            Rectangle {
                visible: root.adapterList.length > 1
                width: parent.width
                height: 40
                color: Theme.surface
                border.width: Tokens.borderWidth
                border.color: Theme.border

                UiText {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.right: switchAdapterButton.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.activeAdapter
                        ? root.activeAdapter.adapterId + " — " + root.activeAdapter.name
                        : "Adapter unavailable"
                    color: Theme.secondaryText
                    font.pixelSize: Tokens.fontSmall
                    elide: Text.ElideRight
                }

                SoftButton {
                    id: switchAdapterButton
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    label: "Switch"
                    glyph: Icons.swap
                    fontSize: Tokens.fontSmall
                    enabled: !root.busy && !root.powerPending
                    onClicked: root.switchAdapter()
                }
            }

            SegmentTabs {
                id: tabBar
                current: root.activeTab
                tabs: [
                    { key: "paired", label: "Paired" },
                    { key: "available", label: "Available" }
                ]
                onPicked: function(key) {
                    root.activeTab = key;
                    root.confirmForgetAddress = "";
                }
            }

            Item {
                visible: root.activeTab === "available"
                width: parent.width
                height: 32

                UiText {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.activeAdapter && root.activeAdapter.discovering
                        ? "Scanning…"
                        : "Available devices"
                    color: root.activeAdapter && root.activeAdapter.discovering ? Theme.accent : Theme.secondaryText
                    font.pixelSize: Tokens.fontSmall
                }

                SoftButton {
                    anchors.right: parent.right
                    label: "Scan"
                    glyph: Icons.refresh
                    fontSize: Tokens.fontSmall
                    enabled: !!root.activeAdapter && root.activeAdapter.enabled
                        && !root.activeAdapter.discovering && !root.busy && !root.powerPending
                    onClicked: root.startScan()
                }
            }

            Item {
                id: listContainer
                width: parent.width
                height: parent.height - 40 - tabBar.height - parent.spacing * 2
                    - (root.adapterList.length > 1 ? 40 + parent.spacing : 0)
                    - (root.activeTab === "available" ? 32 + parent.spacing : 0)

                ListView {
                    id: pairedList
                    anchors.fill: parent
                    visible: root.activeTab === "paired"
                    clip: true
                    spacing: 6
                    model: root.pairedDevices
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        id: pairedDeviceRow
                        required property var modelData
                        readonly property var device: modelData
                        readonly property bool isBusy: root.busy && root.busyAddress === device.address
                        readonly property bool confirmingForget: root.confirmForgetAddress === device.address

                        width: ListView.view.width
                        height: 58
                        color: device.connected ? Theme.tint(Theme.accent, Tokens.selectedTint) : Theme.surface
                        border.width: Tokens.borderWidth
                        border.color: Theme.border

                        Rectangle {
                            id: pairedBadge
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 36
                            height: 36
                            color: pairedDeviceRow.device.connected ? Theme.accent : Theme.raised

                            Icon {
                                anchors.centerIn: parent
                                text: root.deviceGlyph(pairedDeviceRow.device)
                                color: pairedDeviceRow.device.connected ? Theme.accentText : Theme.secondaryText
                                font.pixelSize: Tokens.fontTitle
                            }
                        }

                        Column {
                            anchors.left: pairedBadge.right
                            anchors.leftMargin: 10
                            anchors.right: pairedActions.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            UiText {
                                width: parent.width
                                text: root.deviceName(pairedDeviceRow.device)
                                font.pixelSize: Tokens.fontBody
                                elide: Text.ElideRight
                            }

                            UiText {
                                width: parent.width
                                text: {
                                    const device = pairedDeviceRow.device;
                                    let detail = device.connected ? "Connected" : "Paired";
                                    if (device.batteryAvailable)
                                        detail += "  ·  " + Math.round(device.battery * 100) + "%";
                                    if (pairedDeviceRow.isBusy) {
                                        if (root.busyAction === "connect")
                                            detail = "Connecting…";
                                        else if (root.busyAction === "disconnect")
                                            detail = "Disconnecting…";
                                        else if (root.busyAction === "forget")
                                            detail = "Removing…";
                                    }
                                    return detail;
                                }
                                color: pairedDeviceRow.device.connected ? Theme.accent : Theme.secondaryText
                                font.pixelSize: Tokens.fontCaption
                                elide: Text.ElideRight
                            }
                        }

                        Row {
                            id: pairedActions
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            SoftButton {
                                visible: !pairedDeviceRow.confirmingForget
                                label: pairedDeviceRow.device.connected ? "Disconnect" : "Connect"
                                variant: pairedDeviceRow.device.connected ? "tonal" : "accent"
                                fontSize: Tokens.fontSmall
                                enabled: !root.busy && !root.powerPending
                                    && !!root.activeAdapter && root.activeAdapter.enabled
                                onClicked: root.runDeviceAction(
                                    pairedDeviceRow.device,
                                    pairedDeviceRow.device.connected ? "disconnect" : "connect"
                                )
                            }

                            SoftButton {
                                visible: !pairedDeviceRow.confirmingForget
                                glyph: Icons.trash
                                variant: "ghost"
                                enabled: !root.busy && !root.powerPending && !!root.activeAdapter
                                onClicked: root.requestForget(pairedDeviceRow.device)
                            }

                            SoftButton {
                                visible: pairedDeviceRow.confirmingForget
                                label: "Forget"
                                variant: "danger"
                                fontSize: Tokens.fontSmall
                                enabled: !root.busy && !root.powerPending && !!root.activeAdapter
                                onClicked: root.runDeviceAction(pairedDeviceRow.device, "forget")
                            }

                            SoftButton {
                                visible: pairedDeviceRow.confirmingForget
                                label: "Cancel"
                                variant: "ghost"
                                fontSize: Tokens.fontSmall
                                onClicked: root.confirmForgetAddress = ""
                            }
                        }
                    }
                }

                ListView {
                    id: availableList
                    anchors.fill: parent
                    visible: root.activeTab === "available"
                    clip: true
                    spacing: 6
                    model: root.availableDevices
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        id: availableDeviceRow
                        required property var modelData
                        readonly property var device: modelData
                        readonly property bool isPairing: device.pairing
                            || (root.busy && root.busyAddress === device.address && root.busyAction === "pair")

                        width: ListView.view.width
                        height: 58
                        color: Theme.surface
                        border.width: Tokens.borderWidth
                        border.color: Theme.border

                        Rectangle {
                            id: availableBadge
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: 36
                            height: 36
                            color: Theme.raised

                            Icon {
                                anchors.centerIn: parent
                                text: root.deviceGlyph(availableDeviceRow.device)
                                color: Theme.secondaryText
                                font.pixelSize: Tokens.fontTitle
                            }
                        }

                        Column {
                            anchors.left: availableBadge.right
                            anchors.leftMargin: 10
                            anchors.right: pairButton.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            UiText {
                                width: parent.width
                                text: root.deviceName(availableDeviceRow.device)
                                font.pixelSize: Tokens.fontBody
                                elide: Text.ElideRight
                            }

                            UiText {
                                width: parent.width
                                text: availableDeviceRow.isPairing
                                    ? "Pairing…"
                                    : root.prettyType(availableDeviceRow.device)
                                color: Theme.secondaryText
                                font.pixelSize: Tokens.fontCaption
                                elide: Text.ElideRight
                            }
                        }

                        SoftButton {
                            id: pairButton
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            label: availableDeviceRow.isPairing ? "Cancel" : "Pair"
                            variant: availableDeviceRow.isPairing ? "ghost" : "accent"
                            fontSize: Tokens.fontSmall
                            enabled: !root.powerPending
                                && !!root.activeAdapter && root.activeAdapter.enabled
                                && (!root.busy || (root.busyAction === "pair"
                                    && root.busyAddress === availableDeviceRow.device.address))
                            onClicked: {
                                if (availableDeviceRow.device.pairing
                                        || (root.busy && root.busyAction === "pair"
                                            && root.busyAddress === availableDeviceRow.device.address))
                                    root.cancelPairing(availableDeviceRow.device);
                                else
                                    root.runDeviceAction(availableDeviceRow.device, "pair");
                            }
                        }
                    }
                }

                UiText {
                    anchors.centerIn: parent
                    width: parent.width - 20
                    horizontalAlignment: Text.AlignHCenter
                    text: {
                        if (!root.activeAdapter)
                            return "Bluetooth service or adapter unavailable.";
                        if (!root.activeAdapter.enabled)
                            return "Bluetooth is disabled.";
                        if (root.activeTab === "paired")
                            return root.pairedDevices.length === 0 ? "No paired devices." : "";
                        if (root.activeAdapter.discovering)
                            return "Scanning for devices…";
                        return root.availableDevices.length === 0 ? "No devices found." : "";
                    }
                    visible: root.activeTab === "paired"
                        ? root.pairedDevices.length === 0
                        : root.availableDevices.length === 0
                    color: Theme.secondaryText
                    font.pixelSize: Tokens.fontBody
                    wrapMode: Text.Wrap
                }

                Rectangle {
                    id: agentPrompt

                    readonly property var request: root.agentRequest
                    readonly property bool needsInput: !!request
                        && (request.type === "pin" || request.type === "passkey")
                    readonly property string code: request ? String(request.code || "") : root.agentDisplayCode

                    anchors.fill: parent
                    visible: !!request || root.agentDisplayCode.length > 0
                    color: Theme.surface
                    border.width: Tokens.borderWidth
                    border.color: Theme.border

                    // keep clicks away from the device list underneath
                    MouseArea {
                        anchors.fill: parent
                    }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 40
                        spacing: 10

                        UiText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: root.agentTitle()
                            font.pixelSize: Tokens.fontMedium
                        }

                        UiText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: root.agentDeviceLabel()
                            color: Theme.secondaryText
                            font.pixelSize: Tokens.fontSmall
                            elide: Text.ElideRight
                        }

                        UiText {
                            visible: agentPrompt.code.length > 0
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: agentPrompt.code
                            color: Theme.accent
                            font.pixelSize: Tokens.fontDisplay
                            font.letterSpacing: 6
                        }

                        UiText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: root.agentHint()
                            color: Theme.mutedText
                            font.pixelSize: Tokens.fontCaption
                            wrapMode: Text.Wrap
                        }

                        TextField {
                            id: agentField
                            visible: agentPrompt.needsInput
                            width: parent.width
                            height: 36
                            text: root.agentInput
                            onTextChanged: root.agentInput = text
                            placeholderText: root.agentRequest && root.agentRequest.type === "passkey" ? "000000" : "PIN"
                            selectByMouse: true
                            focus: root.visible && agentPrompt.needsInput
                            color: Theme.text
                            placeholderTextColor: Theme.mutedText
                            horizontalAlignment: TextInput.AlignHCenter
                            font.family: Theme.fontFamily
                            font.weight: Theme.fontWeight
                            font.pixelSize: Tokens.fontMedium
                            background: Rectangle {
                                color: Theme.background
                                border.width: Tokens.borderWidth
                                border.color: agentField.activeFocus ? Theme.accent : Theme.border
                            }
                            Keys.onReturnPressed: root.answerAgent(true)
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 8

                            SoftButton {
                                label: agentPrompt.request ? "Reject" : "Cancel"
                                variant: "ghost"
                                fontSize: Tokens.fontSmall
                                onClicked: {
                                    const device = root.findDevice(root.busyAddress);
                                    if (agentPrompt.request)
                                        root.answerAgent(false);
                                    else if (device)
                                        root.cancelPairing(device);
                                    else
                                        root.finishDeviceAction(true, "Pairing cancelled.");
                                }
                            }

                            SoftButton {
                                visible: !!agentPrompt.request
                                label: agentPrompt.needsInput ? "Submit" : "Confirm"
                                variant: "accent"
                                fontSize: Tokens.fontSmall
                                onClicked: root.answerAgent(true)
                            }
                        }
                    }
                }
            }
        }
    }
}
