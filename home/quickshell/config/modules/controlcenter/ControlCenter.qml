import QtQuick
import qs.core
import qs.modules.controlcenter.pages

// The panel at the right edge. Internet, volume and the control center each have a button on the
// bar; the others are opened from the control center or by IPC. A page is created the first time
// it's opened and then kept. Loading is synchronous: the panel's height comes from the page, so
// the page has to exist before the panel shows.
PopupWindow {
    id: root

    property string page: "home"
    property var opened: ({}) // pages created so far

    readonly property var pages: ({
        home: homePage,
        network: networkPage,
        sound: soundPage,
        bluetooth: bluetoothPage,
        system: systemPage,
        battery: batteryPage
    })
    readonly property var currentPage: root.pages[root.page].item

    side: true
    panelWidth: 400
    panelHeight: root.currentPage ? Math.min(root.maximumHeight, root.currentPage.implicitHeight) : 0

    component Page: Loader {
        id: loader

        required property string name

        anchors.fill: parent
        active: root.opened[loader.name] === true
        visible: root.visible && root.page === loader.name

        Connections {
            target: loader.item

            function onBackRequested() {
                root.page = "home";
            }
        }
    }

    // argument: what to open inside the page, for those that have something
    function openPage(target, argument) {
        const destination = root.pages[target] ? target : "home"; // "notifications" is there too
        if (!root.opened[destination]) {
            const next = Object.assign({}, root.opened);
            next[destination] = true;
            root.opened = next;
        }
        root.page = destination;
        root.open = true;
        if (argument && root.currentPage && root.currentPage.activeTab !== undefined)
            root.currentPage.activeTab = argument;
    }

    function togglePanel(target) {
        if (target === "power") {
            root.closePanel();
            Windows.togglePower();
        } else if (root.open && (!target || root.page === target)) {
            root.closePanel();
        } else {
            root.openPage(target || "home", "");
        }
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: root.open
        onActivated: {
            if (["bluetooth", "system", "battery"].indexOf(root.page) >= 0)
                root.openPage("home", "");
            else
                root.closePanel();
        }
    }

    Page {
        id: homePage
        name: "home"
        sourceComponent: HomePage {
            screenName: root.screen ? root.screen.name : ""
            onPageRequested: function(page) { root.openPage(page, ""); }
        }
    }

    Page {
        id: networkPage
        name: "network"
        sourceComponent: NetworkPage {}
    }

    Page {
        id: soundPage
        name: "sound"
        sourceComponent: SoundPage {}
    }

    Page {
        id: bluetoothPage
        name: "bluetooth"
        sourceComponent: BluetoothPanel {}
    }

    Page {
        id: systemPage
        name: "system"
        sourceComponent: SystemMonitorPanel {}
    }

    Page {
        id: batteryPage
        name: "battery"
        sourceComponent: BatteryPanel {}
    }
}
