import Quickshell
import QtQuick
import qs.components
import qs.services
import qs.style

// Cable and Wi-Fi: the switches, the networks in range and, inside the one that's open, what
// can be done with it. Used by the Internet panel, the control center and the settings.
Column {
    id: root

    property color openColor: Theme.card // of an open network; one step above what's behind it
    property bool cableStatus: true // a second line on the cable, with how it is

    property string openKey: "" // the open network (keyOf), or "+" for a hidden one
    property string error: ""
    property string action: "" // what was asked for here: connect, cancel, forget, disconnect, switch

    // the form of the open network
    property string password: ""
    property string hiddenName: ""
    property bool autoconnect: true
    property bool askPassword: false // the saved password stopped working

    // the ones that don't say their name are joined by typing it
    readonly property var networks: Network.networks.filter(function(network) { return !network.hidden; })

    width: parent ? parent.width : 0

    onVisibleChanged: {
        root.openNetwork("");
        if (root.visible)
            Network.refresh(true);
    }
    Component.onCompleted: if (root.visible) Network.refresh(true)

    function keyOf(network) {
        return network.rawSsid + "\n" + network.security;
    }

    function find(key) {
        return root.networks.find(function(network) { return root.keyOf(network) === key; }) || null;
    }

    function openNetwork(key) {
        const network = root.find(key);
        const saved = network ? Network.savedNetworks[network.rawSsid] : undefined;
        root.password = "";
        root.hiddenName = "";
        root.error = "";
        root.askPassword = false;
        root.autoconnect = saved ? saved.autoconnect : true;
        root.openKey = key;
    }

    // an action that couldn't start says so
    function started(action, result) {
        root.action = action;
        root.error = result === "" ? "" : "Another change is still running.";
    }

    function needsPassword(network) {
        return Network.isProtected(network) && (!Network.isSaved(network) || root.askPassword);
    }

    function connect(network) {
        const withPassword = root.needsPassword(network);
        if (withPassword && root.password.length < 8) {
            root.error = "The password needs at least 8 characters.";
            return;
        }
        root.started("connect", Network.connect(network, withPassword ? root.password : "", root.autoconnect));
    }

    function connectHidden() {
        if (root.hiddenName.length === 0) {
            root.error = "Type the network's name.";
            return;
        }
        if (root.password.length > 0 && root.password.length < 8) {
            root.error = "The password needs at least 8 characters.";
            return;
        }
        root.started("connect", Network.connectHidden(root.hiddenName, root.password));
    }

    Connections {
        target: Network

        function onActionFinished(ok, label, message, passwordRefused) {
            const action = root.action;
            root.action = "";
            if (action.length === 0)
                return;
            root.error = message;
            if (passwordRefused)
                root.askPassword = true;
            if (ok && action !== "cancel" && action !== "save" && action !== "switch")
                root.openNetwork("");
        }
    }

    component Fact: Item {
        property string label: ""
        property string value: ""

        width: parent ? parent.width : 0
        height: visible ? 17 : 0
        visible: value.length > 0

        UiText {
            text: parent.label
            color: Theme.secondaryText
            font.pixelSize: Tokens.fontSmall
        }

        UiText {
            anchors.right: parent.right
            text: parent.value
            textFormat: Text.PlainText
            font.pixelSize: Tokens.fontSmall
        }
    }

    // a row that opens in place
    component Expandable: Rectangle {
        id: expandable

        property string key: ""
        property bool secured: false
        property alias glyph: row.glyph
        property alias glyphSpinning: row.glyphSpinning
        property alias title: row.title
        property alias subtitle: row.subtitle
        property bool current: false
        property alias body: bodyLoader.sourceComponent
        readonly property bool open: root.openKey === expandable.key

        width: root.width
        height: row.height + (expandable.open ? bodyLoader.height + 16 : 0)
        radius: Tokens.radiusRow + 2
        color: expandable.open ? root.openColor : "transparent"

        ListRow {
            id: row
            selected: expandable.current && !expandable.open
            highlight: !expandable.open
            onClicked: root.openNetwork(expandable.open ? "" : expandable.key)

            Icon {
                visible: expandable.secured
                text: Icons.lock
                filled: true
                color: row.contentColor
                font.pixelSize: Tokens.iconSmall
            }
        }

        Loader {
            id: bodyLoader
            x: 46
            y: row.height + 2
            width: expandable.width - 60
            active: expandable.open
            opacity: expandable.open ? 1 : 0

            Behavior on opacity { FadeAnimation {} }
        }
    }

    component PasswordBox: TextBox {
        width: parent ? parent.width : 0
        secret: true
        placeholder: "Network password"
        invalid: root.error.length > 0
        text: root.password
        input.onTextEdited: root.password = input.text
    }

    ListRow {
        visible: Network.ethernetDevice.length > 0
        clickable: false
        glyph: Icons.ethernet
        title: "Cable"
        subtitle: {
            if (!root.cableStatus)
                return "";
            if (Network.ethernetConnected) {
                if (Network.kind === "ethernet" && Network.connectivityProblem.length > 0)
                    return "Connected, " + Network.connectivityProblem;
                return Network.ethernetSpeed.length > 0 ? "Connected, " + Network.ethernetSpeed : "Connected";
            }
            return Network.ethernetState === "unavailable" ? "No cable plugged in" : "Disconnected";
        }

        SoftSwitch {
            checked: Network.ethernetConnected
            enabled: !Network.busy && (Network.ethernetConnected || Network.ethernetState !== "unavailable")
            onClicked: root.started("switch", Network.toggleEthernet())
        }
    }

    // without a Wi-Fi adapter there's only the cable
    ListRow {
        visible: Network.wifiAvailable
        clickable: false
        glyph: Network.wifiEnabled ? Icons.wifi4 : Icons.wifiOff
        title: "Wi-Fi"
        subtitle: {
            if (!Network.wifiEnabled)
                return "Off";
            if (Network.scanning && root.networks.length === 0)
                return "Looking for networks…";
            return root.networks.length === 1 ? "1 network nearby" : root.networks.length + " networks nearby";
        }

        RoundButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: Network.wifiEnabled
            enabled: !Network.scanning && !Network.busy
            glyph: Icons.refresh
            spinning: Network.scanning
            onClicked: Network.scan(true)
        }

        SoftSwitch {
            anchors.verticalCenter: parent.verticalCenter
            checked: Network.wifiEnabled
            enabled: !Network.busy
            onClicked: root.started("switch", Network.setWifiEnabled(!Network.wifiEnabled))
        }
    }

    ErrorNote {
        x: 12
        width: root.width - 24
        topPadding: 6
        bottomPadding: 6
        text: Network.statusError || (root.openKey.length === 0 ? root.error : "")
    }

    Separator {
        visible: Network.wifiAvailable && Network.wifiEnabled
    }

    Repeater {
        // by key, so what's being typed survives a new list
        model: ScriptModel {
            values: Network.wifiEnabled ? root.networks.map(root.keyOf) : []
        }

        delegate: Expandable {
            id: entry

            required property var modelData
            readonly property var network: root.find(entry.modelData)
            readonly property string ssid: entry.network ? entry.network.rawSsid : ""
            readonly property bool connecting: entry.ssid.length > 0 && Network.connectingTo === entry.ssid
            readonly property bool saved: !!entry.network && Network.isSaved(entry.network)

            key: entry.modelData
            current: !!entry.network && entry.network.inUse && !entry.connecting
            secured: !!entry.network && Network.isProtected(entry.network)
            glyph: entry.connecting ? Icons.sync : Network.signalIcon(entry.network ? entry.network.signal : 0)
            glyphSpinning: entry.connecting
            title: entry.ssid
            subtitle: {
                if (entry.connecting)
                    return "Connecting…";
                if (entry.current)
                    return "Connected, " + (Network.kind === "wifi" && Network.connectivityProblem
                        || (entry.secured ? "secured" : "open network"));
                if (entry.saved)
                    return "Saved";
                return entry.secured ? "Secured" : "Open";
            }
            body: entry.connecting ? connectingBody : (entry.current ? connectedBody : connectBody)

            Component {
                id: connectingBody

                Row {
                    layoutDirection: Qt.RightToLeft

                    SoftButton {
                        label: "Cancel"
                        enabled: !Network.cancelling
                        onClicked: {
                            root.action = "cancel";
                            Network.cancelConnect();
                        }
                    }
                }
            }

            Component {
                id: connectedBody

                Column {
                    spacing: 11

                    Column {
                        width: parent.width
                        spacing: 4

                        Fact {
                            label: "IP address"
                            value: Network.wifiIp
                        }

                        Fact {
                            label: "Speed"
                            value: Network.wifiSpeed
                        }

                        Fact {
                            label: "Band"
                            value: entry.network ? entry.network.band : ""
                        }

                        Fact {
                            label: "Security"
                            value: entry.secured ? entry.network.security : "None"
                        }
                    }

                    CheckRow {
                        visible: entry.saved
                        label: "Connect automatically"
                        checked: entry.saved && Network.savedNetworks[entry.ssid].autoconnect
                        onClicked: root.started("save", Network.setAutoconnect(entry.ssid, !checked))
                    }

                    ErrorNote {
                        text: root.error
                    }

                    Row {
                        width: parent.width
                        layoutDirection: Qt.RightToLeft
                        spacing: 8

                        SoftButton {
                            variant: "accent"
                            label: "Disconnect"
                            enabled: !Network.busy
                            onClicked: root.started("disconnect", Network.disconnectWifi())
                        }

                        SoftButton {
                            visible: entry.saved
                            label: "Forget"
                            enabled: !Network.busy
                            onClicked: root.started("forget", Network.forget(entry.ssid))
                        }
                    }
                }
            }

            Component {
                id: connectBody

                Column {
                    id: form

                    readonly property bool supported: !!entry.network && Network.isSupported(entry.network)

                    spacing: 11

                    UiText {
                        width: parent.width
                        visible: text.length > 0
                        text: {
                            if (!form.supported)
                                return "This kind of network needs more than a password (802.1X or WEP). Set it up with nmtui.";
                            return entry.secured ? "" : "Open network: people nearby can see anything that is not encrypted.";
                        }
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontSmall
                        wrapMode: Text.Wrap
                    }

                    PasswordBox {
                        visible: form.supported && !!entry.network && root.needsPassword(entry.network)
                        onSubmitted: root.connect(entry.network)
                        onVisibleChanged: if (visible) input.forceActiveFocus()
                        Component.onCompleted: if (visible) input.forceActiveFocus()
                    }

                    ErrorNote {
                        text: root.error
                    }

                    CheckRow {
                        visible: form.supported
                        label: "Connect automatically"
                        checked: root.autoconnect
                        onClicked: {
                            root.autoconnect = !root.autoconnect;
                            // a saved network remembers it right away
                            if (entry.saved)
                                root.started("save", Network.setAutoconnect(entry.ssid, root.autoconnect));
                        }
                    }

                    Row {
                        width: parent.width
                        layoutDirection: Qt.RightToLeft
                        spacing: 8

                        SoftButton {
                            visible: form.supported
                            variant: "accent"
                            label: "Connect"
                            enabled: !Network.busy
                            onClicked: root.connect(entry.network)
                        }

                        SoftButton {
                            visible: entry.saved
                            label: "Forget"
                            enabled: !Network.busy
                            onClicked: root.started("forget", Network.forget(entry.ssid))
                        }
                    }
                }
            }
        }
    }

    Expandable {
        visible: Network.wifiAvailable && Network.wifiEnabled
        key: "+"
        glyph: Icons.add
        title: open ? "Hidden network" : "Connect to a hidden network"
        body: Column {
            spacing: 11

            TextBox {
                width: parent.width
                placeholder: "Network name (SSID)"
                text: root.hiddenName
                input.onTextEdited: root.hiddenName = input.text
                Component.onCompleted: input.forceActiveFocus()
            }

            PasswordBox {
                onSubmitted: root.connectHidden()
            }

            ErrorNote {
                text: root.error
            }

            Row {
                width: parent.width
                layoutDirection: Qt.RightToLeft
                spacing: 8

                SoftButton {
                    variant: "accent"
                    label: Network.connectingTo.length > 0 ? "Connecting…" : "Connect"
                    enabled: !Network.busy
                    onClicked: root.connectHidden()
                }
            }
        }
    }

    EmptyNote {
        visible: Network.loaded && Network.available && Network.ethernetDevice.length === 0 && !Network.wifiAvailable
        text: "No network adapter"
    }
}
