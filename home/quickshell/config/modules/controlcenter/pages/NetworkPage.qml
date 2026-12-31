import qs.components
import qs.core
import qs.modules.controlcenter
import qs.modules.views
import qs.style

SidePage {
    id: root

    // a network to open, by its name, or "+" for a hidden one (IPC); it may still have to be
    // found
    property string activeTab: ""
    onActiveTabChanged: root.openRequested()
    onVisibleChanged: if (!root.visible) root.activeTab = ""

    function openRequested() {
        const network = view.networks.find(function(network) { return network.rawSsid === root.activeTab; });
        if (root.activeTab !== "+" && !network)
            return;
        view.openNetwork(network ? view.keyOf(network) : "+");
        root.activeTab = "";
    }

    PanelHeader {
        title: "Internet"

        RoundButton {
            filled: true
            glyph: Icons.settings
            onClicked: Windows.openSettings("network")
        }
    }

    NetworkView {
        id: view
        onNetworksChanged: if (root.activeTab.length > 0) root.openRequested()
    }
}
