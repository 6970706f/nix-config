import Quickshell
import QtQuick
import QtQuick.Controls
import qs.components
import qs.services
import qs.style

// The network page: views services/Network and keeps only what belongs to the page itself
// (tab, messages, the password prompt).
PanelPage {
    id: root

    property string activeTab: "wifi"
    property string statusMessage: ""
    property string errorMessage: ""

    property bool passwordPromptVisible: false
    property string passwordInput: ""
    property var pendingNetwork: null

    readonly property bool networkManagerAvailable: Network.available
    readonly property bool wifiEnabled: Network.wifiEnabled
    readonly property string wifiDevice: Network.wifiDevice
    readonly property string wifiState: Network.wifiState
    readonly property string wifiConnection: Network.wifiConnection
    readonly property string wifiSignal: Network.wifiSignal
    readonly property string wifiIp: Network.wifiIp
    readonly property string ethernetDevice: Network.ethernetDevice
    readonly property string ethernetState: Network.ethernetState
    readonly property string ethernetIp: Network.ethernetIp
    readonly property string connectivity: Network.connectivity
    readonly property var wifiNetworks: Network.networks
    readonly property bool statusLoading: Network.refreshing
    readonly property bool scanLoading: Network.scanning
    readonly property bool busy: Network.busy
    readonly property string busyLabel: Network.busyLabel

    implicitHeight: (activeTab === "wifi" ? 466 : 300)

    onVisibleChanged: {
        root.passwordPromptVisible = false;
        root.passwordInput = "";
        if (root.visible) {
            // a NetworkManager that is down stays reported; anything else starts clean
            root.errorMessage = Network.statusError;
            root.statusMessage = "";
            Network.refresh(true);
        }
    }

    Connections {
        target: Network

        function onStatusErrorChanged() {
            if (Network.statusError.length > 0)
                root.errorMessage = Network.statusError;
        }

        function onScanFinished(ok) {
            if (!ok && Network.wifiEnabled && Network.available)
                root.errorMessage = "Could not list Wi-Fi networks.";
        }

        function onActionFinished(ok, label, output) {
            root.passwordInput = "";
            if (ok) {
                root.errorMessage = "";
                root.statusMessage = label.replace(/…$/, "") + " completed.";
            } else {
                root.errorMessage = root.shortOperationError(output);
                root.statusMessage = "";
            }
        }
    }

    function refreshNetworks(forceRescan) {
        root.errorMessage = "";
        Network.scan(forceRescan);
    }

    // an action that didn't start says why on the page
    function started(result, label) {
        if (result === "querying") {
            root.statusMessage = "Wait for the network query to finish.";
            return false;
        }
        if (result !== "")
            return false;
        root.errorMessage = "";
        root.statusMessage = label;
        return true;
    }

    function setWifiEnabled(enabled) {
        root.started(Network.setWifiEnabled(enabled), enabled ? "Enabling Wi-Fi…" : "Disabling Wi-Fi…");
    }

    function disconnectWifi() {
        if (root.wifiDevice.length > 0)
            root.started(Network.disconnectWifi(), "Disconnecting Wi-Fi…");
    }

    function toggleEthernet() {
        if (root.ethernetDevice.length === 0)
            return;
        root.started(Network.toggleEthernet(),
            root.ethernetConnected() ? "Disconnecting Ethernet…" : "Enabling Ethernet…");
    }

    function handleNetworkClick(network) {
        if (root.busy || root.scanLoading || root.statusLoading || network.inUse)
            return;
        if (network.hidden) {
            root.errorMessage = "Hidden networks require an SSID; this panel does not support that flow yet.";
            return;
        }
        if (!network.bssid && !network.rawSsid) {
            root.errorMessage = "This network did not provide a valid identifier.";
            return;
        }

        const securityName = String(network.security || "").toUpperCase();
        if (securityName.indexOf("802.1X") >= 0 || securityName.indexOf("8021X") >= 0 || securityName.indexOf("EAP") >= 0 || securityName.indexOf("WEP") >= 0) {
            root.errorMessage = "This panel supports open and WPA/WPA2/WPA3-Personal networks; WEP and 802.1X require additional configuration.";
            return;
        }

        root.pendingNetwork = network;
        const protectedNetwork = network.security !== "--" && network.security.length > 0;
        if (protectedNetwork && Network.savedNetworks.indexOf(network.rawSsid) < 0) {
            root.passwordInput = "";
            root.passwordPromptVisible = true;
            Qt.callLater(function() { passwordField.forceActiveFocus(); });
        } else {
            root.connectToPendingNetwork("");
        }
    }

    function submitPassword() {
        if (root.passwordInput.length === 0) {
            root.errorMessage = "Enter the network password.";
            return;
        }

        const password = root.passwordInput;
        root.passwordInput = "";
        root.passwordPromptVisible = false;
        root.connectToPendingNetwork(password);
    }

    function connectToPendingNetwork(password) {
        root.passwordInput = "";
        if (!root.networkManagerAvailable || !root.wifiEnabled || root.wifiDevice.length === 0) {
            root.errorMessage = "Enable Wi-Fi and check that an adapter is available.";
            root.passwordPromptVisible = false;
            return;
        }
        root.started(Network.connect(root.pendingNetwork, password), "Connecting to " + root.pendingNetwork.ssid + "…");
    }

    function wifiConnected() {
        return Network.wifiConnected;
    }

    function currentWifiName() {
        for (let i = 0; i < root.wifiNetworks.length; i++) {
            if (root.wifiNetworks[i].inUse)
                return root.wifiNetworks[i].ssid;
        }
        return root.wifiConnection && root.wifiConnection !== "--" ? root.wifiConnection : "current network";
    }

    function ethernetConnected() {
        return Network.ethernetConnected;
    }

    function connectivityLabel() {
        if (root.connectivity === "full")
            return "Internet available";
        if (root.connectivity === "limited")
            return "Limited internet access";
        if (root.connectivity === "portal")
            return "Captive portal detected";
        if (root.connectivity === "none")
            return "No internet access detected";
        return "Internet status unknown";
    }

    function wifiStateLabel() {
        if (!root.networkManagerAvailable)
            return "NetworkManager unavailable";
        if (!root.wifiDevice)
            return "Adapter not detected";
        if (!root.wifiEnabled)
            return "Disabled";
        if (root.wifiConnected())
            return "Connected";
        if (root.wifiState.indexOf("connecting") === 0)
            return "Connecting…";
        if (root.wifiState.indexOf("unavailable") === 0)
            return "Unavailable";
        return "Disconnected";
    }

    function ethernetStateLabel() {
        if (!root.networkManagerAvailable)
            return "NetworkManager unavailable";
        if (!root.ethernetDevice)
            return "Interface not detected";
        if (root.ethernetConnected()) {
            if (root.connectivity === "none")
                return "Connected · no internet access detected";
            if (root.connectivity === "limited")
                return "Connected · limited access";
            if (root.connectivity === "portal")
                return "Connected · captive portal";
            if (root.connectivity === "unknown")
                return "Connected · internet status unknown";
            return "Connected";
        }
        if (root.ethernetState.indexOf("connecting") === 0)
            return "Connecting…";
        if (root.ethernetState.indexOf("unavailable") === 0)
            return "Unavailable · check the cable";
        return "Disconnected";
    }

    function shortOperationError(rawOutput) {
        const details = String(rawOutput || "").trim();
        const lower = details.toLowerCase();
        if (lower.indexOf("secrets were required") >= 0 || lower.indexOf("no agents were available") >= 0)
            return "Could not obtain network credentials.";
        if (lower.indexOf("not authorized") >= 0 || lower.indexOf("permission denied") >= 0)
            return "Operation denied by system permissions.";
        if (lower.indexOf("no network with ssid") >= 0 || lower.indexOf("no suitable device") >= 0)
            return "Network or adapter unavailable.";
        if (details.length === 0)
            return "The operation failed. Check NetworkManager and system permissions.";
        return details.length > 150 ? details.substring(0, 147) + "…" : details;
    }

    function signalGlyph(signal) {
        if (signal >= 75)
            return Icons.wifi4;
        if (signal >= 50)
            return Icons.wifi3;
        if (signal >= 25)
            return Icons.wifi2;
        return Icons.wifi1;
    }

    readonly property bool controlsIdle: !root.busy && !root.statusLoading && !root.scanLoading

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
                glyph: root.activeTab === "wifi" ? Icons.wifi4 : Icons.ethernet
                accent: Theme.accent
                title: "Network"
                subtitle: root.errorMessage.length > 0
                    ? "Needs attention"
                    : (root.statusLoading ? "Refreshing…" : (root.busy ? "Working…" : root.connectivityLabel()))
            }

            SegmentTabs {
                id: tabBar
                accent: Theme.accent
                current: root.activeTab
                tabs: [
                    { key: "wifi", label: "Wi-Fi" },
                    { key: "ethernet", label: "Ethernet" }
                ]
                onPicked: function(key) { root.activeTab = key; }
            }

            Column {
                id: wifiPage
                visible: root.activeTab === "wifi"
                width: parent.width
                spacing: 8

                Rectangle {
                    width: parent.width
                    height: 62
                    color: root.wifiConnected() ? Theme.tint(Theme.accent, Tokens.selectedTint) : Theme.surface
                    border.width: Tokens.borderWidth
                    border.color: Theme.border

                    Icon {
                        id: wifiStateIcon
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.wifiEnabled
                            ? root.signalGlyph(parseInt(root.wifiSignal, 10) || 0)
                            : Icons.wifiOff
                        color: root.wifiConnected() ? Theme.accent : Theme.mutedText
                        font.pixelSize: Tokens.fontDisplaySmall
                    }

                    Column {
                        anchors.left: wifiStateIcon.right
                        anchors.leftMargin: 12
                        anchors.right: wifiSwitch.left
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        UiText {
                            width: parent.width
                            text: root.wifiConnected() ? root.currentWifiName() : "No Wi-Fi network connected"
                            font.pixelSize: Tokens.fontDefault
                            elide: Text.ElideRight
                        }

                        UiText {
                            width: parent.width
                            text: root.wifiStateLabel() + (root.wifiIp ? "  ·  " + root.wifiIp : "")
                            color: Theme.secondaryText
                            font.pixelSize: Tokens.fontCaption
                            elide: Text.ElideRight
                        }
                    }

                    SoftSwitch {
                        id: wifiSwitch
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        accent: Theme.accent
                        checked: root.wifiEnabled
                        enabled: root.networkManagerAvailable && root.controlsIdle
                        onClicked: root.setWifiEnabled(!root.wifiEnabled)
                    }
                }

                Item {
                    width: parent.width
                    height: 32

                    UiText {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Networks"
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontSmall
                    }

                    Row {
                        anchors.right: parent.right
                        spacing: 6

                        SoftButton {
                            visible: root.wifiConnected()
                            label: "Disconnect"
                            fontSize: Tokens.fontSmall
                            enabled: root.networkManagerAvailable && root.controlsIdle
                            onClicked: root.disconnectWifi()
                        }

                        SoftButton {
                            label: root.scanLoading ? "Scanning…" : "Refresh"
                            glyph: Icons.refresh
                            fontSize: Tokens.fontSmall
                            enabled: root.networkManagerAvailable && root.wifiEnabled && root.controlsIdle
                            onClicked: root.refreshNetworks(true)
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: root.passwordPromptVisible ? 112 : 192

                    ListView {
                        id: wifiList
                        anchors.fill: parent
                        clip: true
                        spacing: 2
                        model: root.wifiNetworks
                        boundsBehavior: Flickable.StopAtBounds

                        delegate: Rectangle {
                            id: networkRow
                            required property var modelData
                            width: wifiList.width
                            height: 38
                            color: modelData.inUse
                                ? Theme.selected
                                : (networkRowMouse.containsMouse ? Theme.hover : "transparent")

                            Icon {
                                id: networkSignalIcon
                                x: 10
                                anchors.verticalCenter: parent.verticalCenter
                                width: 18
                                text: root.signalGlyph(networkRow.modelData.signal)
                                color: networkRow.modelData.inUse ? Theme.accent : Theme.secondaryText
                                font.pixelSize: Tokens.fontLarge
                            }

                            UiText {
                                anchors.left: networkSignalIcon.right
                                anchors.leftMargin: 10
                                anchors.right: networkMeta.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: networkRow.modelData.ssid
                                font.pixelSize: Tokens.fontBody
                                elide: Text.ElideRight
                            }

                            Row {
                                id: networkMeta
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6

                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: networkRow.modelData.signal > 0 ? networkRow.modelData.signal + "%" : "--"
                                    color: Theme.secondaryText
                                    font.pixelSize: Tokens.fontSmall
                                }

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: networkRow.modelData.security !== "--"
                                    text: Icons.lock
                                    color: Theme.mutedText
                                    font.pixelSize: Tokens.fontBody
                                }

                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: networkRow.modelData.inUse
                                    text: Icons.check
                                    color: Theme.accent
                                    font.pixelSize: Tokens.fontMedium
                                }
                            }

                            MouseArea {
                                id: networkRowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !root.busy && !root.scanLoading && !root.statusLoading && !networkRow.modelData.inUse
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.handleNetworkClick(networkRow.modelData)
                            }
                        }
                    }

                    UiText {
                        anchors.centerIn: parent
                        visible: root.wifiNetworks.length === 0
                            && (root.scanLoading || (root.wifiEnabled && root.wifiDevice.length > 0))
                        text: root.scanLoading ? "Scanning for available networks…" : "No networks found. Refresh the list."
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontBody
                    }
                }

                Rectangle {
                    visible: root.passwordPromptVisible
                    width: parent.width
                    height: 76
                    color: Theme.surface
                    border.width: Tokens.borderWidth
                    border.color: Theme.border

                    UiText {
                        x: 12
                        y: 8
                        width: parent.width - 24
                        text: "Password for " + (root.pendingNetwork ? root.pendingNetwork.ssid : "")
                        font.pixelSize: Tokens.fontBody
                        elide: Text.ElideRight
                    }

                    Row {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 8
                        height: 32
                        spacing: 5

                        TextField {
                            id: passwordField
                            width: parent.width - cancelPasswordButton.width - connectPasswordButton.width - parent.spacing * 2
                            height: parent.height
                            text: root.passwordInput
                            onTextChanged: root.passwordInput = text
                            placeholderText: "Wi-Fi password"
                            echoMode: TextInput.Password
                            selectByMouse: true
                            focus: root.visible && root.passwordPromptVisible
                            color: Theme.text
                            placeholderTextColor: Theme.mutedText
                            font.family: Theme.fontFamily
                            font.weight: Theme.fontWeight
                            font.pixelSize: Tokens.fontBody
                            leftPadding: 12
                            rightPadding: 12
                            background: Rectangle {
                                color: Theme.background
                                border.width: Tokens.borderWidth
                                border.color: passwordField.activeFocus ? Theme.accent : Theme.border
                            }
                            Keys.onReturnPressed: root.submitPassword()
                        }

                        SoftButton {
                            id: cancelPasswordButton
                            label: "Cancel"
                            fontSize: Tokens.fontSmall
                            variant: "ghost"
                            onClicked: {
                                root.passwordInput = "";
                                root.passwordPromptVisible = false;
                            }
                        }

                        SoftButton {
                            id: connectPasswordButton
                            label: "Connect"
                            fontSize: Tokens.fontSmall
                            variant: "accent"
                            accent: Theme.accent
                            enabled: !root.busy
                            onClicked: root.submitPassword()
                        }
                    }
                }
            }

            Column {
                id: ethernetPage
                visible: root.activeTab === "ethernet"
                width: parent.width
                spacing: 8

                Rectangle {
                    width: parent.width
                    height: 62
                    color: root.ethernetConnected() ? Theme.tint(Theme.accent, Tokens.selectedTint) : Theme.surface
                    border.width: Tokens.borderWidth
                    border.color: Theme.border

                    Icon {
                        id: ethernetStateIcon
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: Icons.ethernet
                        color: root.ethernetConnected() ? Theme.accent : Theme.mutedText
                        font.pixelSize: Tokens.fontDisplaySmall
                    }

                    Column {
                        anchors.left: ethernetStateIcon.right
                        anchors.leftMargin: 12
                        anchors.right: ethernetToggleButton.left
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        UiText {
                            width: parent.width
                            text: root.ethernetStateLabel()
                            font.pixelSize: Tokens.fontDefault
                            elide: Text.ElideRight
                        }

                        UiText {
                            width: parent.width
                            text: root.ethernetDevice ? "Interface: " + root.ethernetDevice : "Interface: not detected"
                            color: Theme.secondaryText
                            font.pixelSize: Tokens.fontCaption
                            elide: Text.ElideRight
                        }
                    }

                    SoftButton {
                        id: ethernetToggleButton
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        label: root.ethernetConnected() ? "Disconnect" : "Enable"
                        fontSize: Tokens.fontSmall
                        enabled: root.networkManagerAvailable && !!root.ethernetDevice && root.controlsIdle
                        onClicked: root.toggleEthernet()
                    }
                }

                StatTile {
                    width: parent.width
                    label: "IPv4 address"
                    value: root.ethernetIp || "unavailable"
                }
            }

            UiText {
                width: parent.width
                height: 18
                text: root.errorMessage.length > 0
                    ? root.errorMessage
                    : (root.statusMessage.length > 0 ? root.statusMessage : root.connectivityLabel())
                color: root.errorMessage.length > 0 ? Theme.error : Theme.secondaryText
                font.pixelSize: Tokens.fontSmall
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }
        }
    }
}
