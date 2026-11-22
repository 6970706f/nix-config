import Quickshell
import QtQuick
import QtQuick.Controls
import qs.components
import qs.services
import qs.style

// The Bluetooth page: a view over services/BluetoothService, which owns the adapter, the
// devices and the running operation (shared with the bar and every screen's page). What's
// kept here is this page's own: its tab and a forget waiting for confirmation.
PanelPage {
    id: root

    property string activeTab: "paired"
    property string confirmForgetAddress: ""

    implicitHeight: 430

    onVisibleChanged: {
        root.confirmForgetAddress = "";
        if (root.visible)
            BluetoothService.clearMessages();
        else
            BluetoothService.release();
    }

    Connections {
        target: BluetoothService

        function onOperationFinished(ok, action) {
            if (ok)
                root.confirmForgetAddress = "";
        }

        function onPaired() {
            root.activeTab = "paired";
        }
    }

    // every action starts by dropping a pending forget confirmation
    function selectNextAdapter() {
        if (BluetoothService.adapters.length < 2 || BluetoothService.busy || BluetoothService.powerPending)
            return;
        root.confirmForgetAddress = "";
        BluetoothService.selectNextAdapter();
    }

    function togglePower() {
        if (!BluetoothService.adapter || BluetoothService.powerPending || BluetoothService.busy)
            return;
        root.confirmForgetAddress = "";
        BluetoothService.togglePower();
    }

    function startScan() {
        if (!BluetoothService.enabled || BluetoothService.powerPending || BluetoothService.busy)
            return;
        root.confirmForgetAddress = "";
        BluetoothService.startScan();
    }

    function runDeviceAction(device, action) {
        if (!device || BluetoothService.busy || BluetoothService.powerPending)
            return;
        if (BluetoothService.adapter && (BluetoothService.adapter.enabled || action === "forget"))
            root.confirmForgetAddress = "";
        // a device that isn't paired yet is paired from the other tab
        if (BluetoothService.runDeviceAction(device, action) === "not paired")
            root.activeTab = "available";
    }

    function requestForget(device) {
        if (!device || BluetoothService.busy || BluetoothService.powerPending)
            return;
        BluetoothService.clearMessages();
        root.confirmForgetAddress = device.address;
    }

    function agentTitle() {
        const request = BluetoothService.agentRequest;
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
        const request = BluetoothService.agentRequest;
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
        const address = BluetoothService.agentRequest
            ? BluetoothService.agentRequest.address
            : BluetoothService.busyAddress;
        const device = BluetoothService.findDevice(address);
        return device ? BluetoothService.deviceName(device) + "  ·  " + address : String(address || "");
    }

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
                glyph: BluetoothService.enabled ? Icons.bluetooth : Icons.bluetoothOff
                accent: Theme.accent
                title: "Bluetooth"
                subtitle: BluetoothService.errorMessage.length > 0
                    ? BluetoothService.errorMessage
                    : (BluetoothService.statusMessage.length > 0
                        ? BluetoothService.statusMessage
                        : (BluetoothService.adapterStatus === "UNAVAILABLE"
                            ? "Bluetooth service unavailable."
                            : (BluetoothService.adapterStatus === "OFF"
                                ? "Bluetooth is disabled."
                                : "Bluetooth ready.")))

                SoftSwitch {
                    anchors.verticalCenter: parent.verticalCenter
                    checked: BluetoothService.powerPending ? BluetoothService.powerTargetEnabled : BluetoothService.enabled
                    enabled: !!BluetoothService.adapter && !BluetoothService.busy && !BluetoothService.powerPending
                    onClicked: root.togglePower()
                }
            }

            Rectangle {
                visible: BluetoothService.adapters.length > 1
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
                    text: BluetoothService.adapter
                        ? BluetoothService.adapter.adapterId + " — " + BluetoothService.adapter.name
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
                    enabled: !BluetoothService.busy && !BluetoothService.powerPending
                    onClicked: root.selectNextAdapter()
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
                    text: BluetoothService.adapter && BluetoothService.adapter.discovering
                        ? "Scanning…"
                        : "Available devices"
                    color: BluetoothService.adapter && BluetoothService.adapter.discovering ? Theme.accent : Theme.secondaryText
                    font.pixelSize: Tokens.fontSmall
                }

                SoftButton {
                    anchors.right: parent.right
                    label: "Scan"
                    glyph: Icons.refresh
                    fontSize: Tokens.fontSmall
                    enabled: !!BluetoothService.adapter && BluetoothService.adapter.enabled
                        && !BluetoothService.adapter.discovering && !BluetoothService.busy && !BluetoothService.powerPending
                    onClicked: root.startScan()
                }
            }

            Item {
                id: listContainer
                width: parent.width
                height: parent.height - 40 - tabBar.height - parent.spacing * 2
                    - (BluetoothService.adapters.length > 1 ? 40 + parent.spacing : 0)
                    - (root.activeTab === "available" ? 32 + parent.spacing : 0)

                ListView {
                    id: pairedList
                    anchors.fill: parent
                    visible: root.activeTab === "paired"
                    clip: true
                    spacing: 6
                    model: BluetoothService.pairedDevices
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        id: pairedDeviceRow
                        required property var modelData
                        readonly property var device: modelData
                        readonly property bool isBusy: BluetoothService.busy && BluetoothService.busyAddress === device.address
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
                                text: BluetoothService.deviceGlyph(pairedDeviceRow.device)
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
                                text: BluetoothService.deviceName(pairedDeviceRow.device)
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
                                        if (BluetoothService.busyAction === "connect")
                                            detail = "Connecting…";
                                        else if (BluetoothService.busyAction === "disconnect")
                                            detail = "Disconnecting…";
                                        else if (BluetoothService.busyAction === "forget")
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
                                enabled: !BluetoothService.busy && !BluetoothService.powerPending
                                    && !!BluetoothService.adapter && BluetoothService.adapter.enabled
                                onClicked: root.runDeviceAction(
                                    pairedDeviceRow.device,
                                    pairedDeviceRow.device.connected ? "disconnect" : "connect"
                                )
                            }

                            SoftButton {
                                visible: !pairedDeviceRow.confirmingForget
                                glyph: Icons.trash
                                variant: "ghost"
                                enabled: !BluetoothService.busy && !BluetoothService.powerPending && !!BluetoothService.adapter
                                onClicked: root.requestForget(pairedDeviceRow.device)
                            }

                            SoftButton {
                                visible: pairedDeviceRow.confirmingForget
                                label: "Forget"
                                variant: "danger"
                                fontSize: Tokens.fontSmall
                                enabled: !BluetoothService.busy && !BluetoothService.powerPending && !!BluetoothService.adapter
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
                    model: BluetoothService.availableDevices
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        id: availableDeviceRow
                        required property var modelData
                        readonly property var device: modelData
                        readonly property bool isPairing: device.pairing
                            || (BluetoothService.busy && BluetoothService.busyAddress === device.address && BluetoothService.busyAction === "pair")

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
                                text: BluetoothService.deviceGlyph(availableDeviceRow.device)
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
                                text: BluetoothService.deviceName(availableDeviceRow.device)
                                font.pixelSize: Tokens.fontBody
                                elide: Text.ElideRight
                            }

                            UiText {
                                width: parent.width
                                text: availableDeviceRow.isPairing
                                    ? "Pairing…"
                                    : BluetoothService.prettyType(availableDeviceRow.device)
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
                            enabled: !BluetoothService.powerPending
                                && !!BluetoothService.adapter && BluetoothService.adapter.enabled
                                && (!BluetoothService.busy || (BluetoothService.busyAction === "pair"
                                    && BluetoothService.busyAddress === availableDeviceRow.device.address))
                            onClicked: {
                                if (availableDeviceRow.device.pairing
                                        || (BluetoothService.busy && BluetoothService.busyAction === "pair"
                                            && BluetoothService.busyAddress === availableDeviceRow.device.address))
                                    BluetoothService.cancelPairing(availableDeviceRow.device);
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
                        if (!BluetoothService.adapter)
                            return "Bluetooth service or adapter unavailable.";
                        if (!BluetoothService.adapter.enabled)
                            return "Bluetooth is disabled.";
                        if (root.activeTab === "paired")
                            return BluetoothService.pairedDevices.length === 0 ? "No paired devices." : "";
                        if (BluetoothService.adapter.discovering)
                            return "Scanning for devices…";
                        return BluetoothService.availableDevices.length === 0 ? "No devices found." : "";
                    }
                    visible: root.activeTab === "paired"
                        ? BluetoothService.pairedDevices.length === 0
                        : BluetoothService.availableDevices.length === 0
                    color: Theme.secondaryText
                    font.pixelSize: Tokens.fontBody
                    wrapMode: Text.Wrap
                }

                Rectangle {
                    id: agentPrompt

                    readonly property var request: BluetoothService.agentRequest
                    readonly property bool needsInput: !!request
                        && (request.type === "pin" || request.type === "passkey")
                    readonly property string code: request ? String(request.code || "") : BluetoothService.agentDisplayCode

                    anchors.fill: parent
                    visible: !!request || BluetoothService.agentDisplayCode.length > 0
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
                            text: BluetoothService.agentInput
                            onTextChanged: BluetoothService.agentInput = text
                            placeholderText: BluetoothService.agentRequest && BluetoothService.agentRequest.type === "passkey" ? "000000" : "PIN"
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
                            Keys.onReturnPressed: BluetoothService.answerAgent(true)
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 8

                            SoftButton {
                                label: agentPrompt.request ? "Reject" : "Cancel"
                                variant: "ghost"
                                fontSize: Tokens.fontSmall
                                onClicked: {
                                    if (agentPrompt.request)
                                        BluetoothService.answerAgent(false);
                                    else
                                        BluetoothService.cancelPairing(
                                            BluetoothService.findDevice(BluetoothService.busyAddress));
                                }
                            }

                            SoftButton {
                                visible: !!agentPrompt.request
                                label: agentPrompt.needsInput ? "Submit" : "Confirm"
                                variant: "accent"
                                fontSize: Tokens.fontSmall
                                onClicked: BluetoothService.answerAgent(true)
                            }
                        }
                    }
                }
            }
        }
    }
}
