import Quickshell
import QtQuick
import qs.modules.bar
import qs.modules.notifications
import qs.modules.panels

BarPopup {
    id: root

    property string page: "home"

    readonly property var pages: ({
        home: homePage,
        network: networkPage,
        bluetooth: bluetoothPage,
        sound: soundPage,
        system: systemPage,
        battery: batteryPage,
        power: powerPage,
        notifications: notificationsPage
    })

    implicitWidth: 420
    implicitHeight: (root.pages[root.page] || homePage).implicitHeight

    function openPage(target, argument) {
        const destination = root.pages[target] ? target : "home";
        const item = root.pages[destination];
        if (argument && item.activeTab !== undefined)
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

    function toggleOnScreen(screenName, target) {
        const screen = root.anchorWindow ? root.anchorWindow.screen : null;
        const matches = screen && (screenName.length > 0
            ? screen.name === screenName
            : screen === Quickshell.screens[0]);
        if (matches)
            BarPopups.toggle(root, target);
    }

    Connections {
        target: NotificationService

        function onCenterToggleRequested(screenName) {
            root.toggleOnScreen(screenName, "notifications");
        }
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

    HomePage {
        id: homePage
        anchors.fill: parent
        visible: root.visible && root.page === "home"
        onPageRequested: function(page, argument) { root.openPage(page, argument); }
    }

    NetworkPanel {
        id: networkPage
        anchors.fill: parent
        visible: root.visible && root.page === "network"
        onBackRequested: root.page = "home"
    }

    BluetoothPanel {
        id: bluetoothPage
        anchors.fill: parent
        visible: root.visible && root.page === "bluetooth"
        onBackRequested: root.page = "home"
    }

    SoundPanel {
        id: soundPage
        anchors.fill: parent
        visible: root.visible && root.page === "sound"
        onBackRequested: root.page = "home"
    }

    SystemMonitorPanel {
        id: systemPage
        anchors.fill: parent
        visible: root.visible && root.page === "system"
        onBackRequested: root.page = "home"
    }

    BatteryPanel {
        id: batteryPage
        anchors.fill: parent
        visible: root.visible && root.page === "battery"
        onBackRequested: root.page = "home"
    }

    PowerPanel {
        id: powerPage
        anchors.fill: parent
        visible: root.visible && root.page === "power"
        onBackRequested: root.page = "home"
        onCloseRequested: root.closePanel()
    }

    NotificationCenter {
        id: notificationsPage
        anchors.fill: parent
        visible: root.visible && root.page === "notifications"
        onBackRequested: root.page = "home"
        onCloseRequested: root.closePanel()
    }
}
