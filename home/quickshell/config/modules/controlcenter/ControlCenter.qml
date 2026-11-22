import Quickshell
import QtQuick
import qs.core
import qs.modules.controlcenter.pages
import qs.modules.notifications

// The control center popup. Home is built with it; every other page is created the first time
// it's opened and then kept, so its state (tabs, scroll, lists) survives closing the popup.
// Loading is synchronous: the popup's height comes from the page, so the page has to exist
// before the popup shows.
PopupWindow {
    id: root

    property string page: "home"
    // pages created so far
    property var opened: ({ home: true })

    readonly property var pages: ({
        home: homeLoader,
        network: networkLoader,
        bluetooth: bluetoothLoader,
        sound: soundLoader,
        system: systemLoader,
        battery: batteryLoader,
        power: powerLoader,
        notifications: notificationsLoader
    })

    panelWidth: 420
    panelHeight: {
        const loader = root.pages[root.page] || homeLoader;
        return loader.item ? loader.item.implicitHeight : 0;
    }

    function pageVisible(name) {
        return root.visible && root.page === name;
    }

    function openPage(target, argument) {
        const destination = root.pages[target] ? target : "home";
        if (!root.opened[destination]) {
            const next = Object.assign({}, root.opened);
            next[destination] = true;
            root.opened = next;
        }
        const item = root.pages[destination].item;
        if (argument && item && item.activeTab !== undefined)
            item.activeTab = argument;
        root.page = destination;
        root.visible = true;
    }

    function togglePanel(target) {
        if (root.visible && (!target || root.page === target))
            root.closePanel();
        else
            root.openPage(target || "home");
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: {
            if (root.page === "home")
                root.closePanel();
            else
                root.page = "home";
        }
    }

    Loader {
        id: homeLoader
        anchors.fill: parent
        sourceComponent: HomePage {
            visible: root.pageVisible("home")
            onPageRequested: function(page, argument) { root.openPage(page, argument); }
        }
    }

    Loader {
        id: networkLoader
        anchors.fill: parent
        active: root.opened.network === true
        sourceComponent: NetworkPanel {
            visible: root.pageVisible("network")
            onBackRequested: root.page = "home"
        }
    }

    Loader {
        id: bluetoothLoader
        anchors.fill: parent
        active: root.opened.bluetooth === true
        sourceComponent: BluetoothPanel {
            visible: root.pageVisible("bluetooth")
            onBackRequested: root.page = "home"
        }
    }

    Loader {
        id: soundLoader
        anchors.fill: parent
        active: root.opened.sound === true
        sourceComponent: SoundPanel {
            visible: root.pageVisible("sound")
            onBackRequested: root.page = "home"
        }
    }

    Loader {
        id: systemLoader
        anchors.fill: parent
        active: root.opened.system === true
        sourceComponent: SystemMonitorPanel {
            visible: root.pageVisible("system")
            onBackRequested: root.page = "home"
        }
    }

    Loader {
        id: batteryLoader
        anchors.fill: parent
        active: root.opened.battery === true
        sourceComponent: BatteryPanel {
            visible: root.pageVisible("battery")
            onBackRequested: root.page = "home"
        }
    }

    Loader {
        id: powerLoader
        anchors.fill: parent
        active: root.opened.power === true
        sourceComponent: PowerPanel {
            visible: root.pageVisible("power")
            onBackRequested: root.page = "home"
            onCloseRequested: root.closePanel()
        }
    }

    Loader {
        id: notificationsLoader
        anchors.fill: parent
        active: root.opened.notifications === true
        sourceComponent: NotificationCenter {
            visible: root.pageVisible("notifications")
            onBackRequested: root.page = "home"
            onCloseRequested: root.closePanel()
        }
    }
}
