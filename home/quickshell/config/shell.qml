import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.modules.bar
import qs.modules.controlcenter
import qs.modules.launcher
import qs.modules.notifications
import qs.modules.panels
import qs.services

Scope {
    id: root

    property var appLauncherInstances: []

    signal controlCenterRequested(string screenName, string page)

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

    function toggleAppLauncher() {
        const monitor = Hyprland.focusedMonitor;
        const launcher = root.appLauncherInstances.find(function(candidate) {
            return monitor && candidate.anchorWindow.screen
                && candidate.anchorWindow.screen.name === monitor.name;
        }) || root.appLauncherInstances[0] || null;

        if (launcher) {
            BarPopups.toggle(launcher);
        } else {
            console.warn("AppLauncher IPC: no launcher instance is registered.");
        }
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

            MusicPlayer {
                anchors.left: clockTab.right
                anchors.right: statusTray.left
                anchors.top: parent.top
                anchorWindow: barWindow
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
