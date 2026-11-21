import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.modules.bar
import qs.modules.controlcenter
import qs.modules.launcher
import qs.modules.lock
import qs.modules.notifications
import qs.modules.panels
import qs.services

Scope {
    id: root

    property var appLauncherInstances: []

    signal controlCenterRequested(string screenName, string page)
    signal calendarRequested(string screenName)

    function registerAppLauncher(instance) {
        const instances = root.appLauncherInstances.slice();

        if (instances.indexOf(instance) === -1) {
            instances.push(instance);
            root.appLauncherInstances = instances;
        }
    }

    function unregisterAppLauncher(instance) {
        root.appLauncherInstances = root.appLauncherInstances.filter(
            function(candidate) {
                return candidate !== instance;
            }
        );
    }

    function focusedAppLauncher() {
        const monitor = Hyprland.focusedMonitor;
        const launcher = root.appLauncherInstances.find(function(candidate) {
            return monitor && candidate.anchorWindow.screen
                && candidate.anchorWindow.screen.name === monitor.name;
        }) || root.appLauncherInstances[0] || null;

        if (!launcher)
            console.warn("AppLauncher IPC: no launcher instance is registered.");
        return launcher;
    }

    function toggleAppLauncher() {
        const launcher = root.focusedAppLauncher();
        if (launcher)
            BarPopups.toggle(launcher);
    }

    function openAppLauncher(query) {
        const launcher = root.focusedAppLauncher();
        if (!launcher)
            return;
        BarPopups.closeActive(launcher);
        launcher.openWithQuery(query);
    }

    function requestControlCenter(page) {
        const monitor = Hyprland.focusedMonitor;
        root.controlCenterRequested(monitor ? monitor.name : "", page);
    }

    IpcHandler {
        target: "appLauncher"

        function toggle(): void {
            root.toggleAppLauncher();
        }

        function open(query: string): void {
            root.openAppLauncher(query);
        }
    }

    IpcHandler {
        target: "calendar"

        function toggle(): void {
            const monitor = Hyprland.focusedMonitor;
            root.calendarRequested(monitor ? monitor.name : "");
        }
    }

    IpcHandler {
        target: "shell"

        function closePopups(): void {
            BarPopups.closeActive();
        }
    }

    IpcHandler {
        target: "controlCenter"

        function toggle(): void {
            root.requestControlCenter("home");
        }

        function togglePage(page: string): void {
            root.requestControlCenter(page);
        }
    }

    NotificationPopups {}

    LockScreen {}

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: barWindow

            required property var modelData
            screen: modelData

            anchors {
                top: true
                left: true
                right: true
            }

            implicitHeight: Theme.barHeight
            exclusiveZone: Theme.barHeight
            color: Theme.background

            // the popup overlays start below the bar, so a click on its empty parts closes them here
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: BarPopups.closeActive()
            }

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.border
            }

            BarTab {
                id: leftTab
                anchors.left: parent.left
                anchors.top: parent.top
                rightEdge: true

                LauncherButton {
                    onClicked: BarPopups.toggle(appLauncher)
                }

                WorkspaceList {
                    anchors.verticalCenter: parent.verticalCenter
                    barScreen: barWindow.screen
                }
            }

            BarTab {
                id: clockTab
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                leftEdge: true
                rightEdge: true

                ClockButton {
                    id: clockButton
                    onClicked: BarPopups.toggle(calendarPanel)
                }
            }

            StatusTray {
                id: statusTray
                anchors.right: parent.right
                anchors.top: parent.top
                open: controlCenter.visible
                onClicked: BarPopups.toggle(controlCenter)
            }

            ControlCenter {
                id: controlCenter
                anchorWindow: barWindow
                anchorItem: statusTray
            }

            Connections {
                target: root

                function onControlCenterRequested(screenName, page) {
                    controlCenter.toggleOnScreen(screenName, page);
                }

                function onCalendarRequested(screenName) {
                    const matches = screenName.length > 0
                        ? barWindow.screen.name === screenName
                        : barWindow.screen === Quickshell.screens[0];
                    if (matches)
                        BarPopups.toggle(calendarPanel);
                }
            }

            CalendarPanel {
                id: calendarPanel
                anchorWindow: barWindow
                anchorItem: clockButton
            }

            AppLauncher {
                id: appLauncher
                anchorWindow: barWindow

                Component.onCompleted: {
                    root.registerAppLauncher(appLauncher);
                }

                Component.onDestruction: {
                    root.unregisterAppLauncher(appLauncher);
                }
            }
        }
    }
}
