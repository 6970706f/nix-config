import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.components
import qs.core
import qs.modules.calendar
import qs.modules.controlcenter
import qs.modules.launcher
import qs.services
import qs.style

// One screen's bar, transparent over the wallpaper, and the surfaces that open on that screen.
// They register with Screens, so IPC and keyboard actions open the ones on the focused monitor.
// Its middle is left empty for the notch (modules/notch), which is a window of its own.
Scope {
    id: root

    required property var modelData

    readonly property string screenName: root.modelData ? root.modelData.name : ""

    readonly property var surfaces: ({
        launcher: appLauncher,
        controlCenter: controlCenter,
        calendar: calendarPanel
    })

    Component.onCompleted: {
        for (const kind in root.surfaces)
            Screens.register(root.screenName, kind, root.surfaces[kind]);
    }

    Component.onDestruction: {
        for (const kind in root.surfaces)
            Screens.unregister(root.screenName, kind, root.surfaces[kind]);
    }

    function openLauncher(query) {
        Popups.closeActive(appLauncher);
        appLauncher.openWithQuery(query);
    }

    WallpaperShade {
        screen: root.modelData
    }

    PanelWindow {
        id: barWindow

        screen: root.modelData
        anchors {
            top: true
            left: true
            right: true
        }
        implicitHeight: Tokens.barHeight
        exclusiveZone: Tokens.barHeight
        color: "transparent"

        // stays in sight over the wallpaper carousel, which covers the screen
        WlrLayershell.layer: Windows.wallpaperOpen ? WlrLayer.Overlay : WlrLayer.Top

        // the popups start below the bar, so a click on its empty parts closes them here
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: Popups.closeActive()
        }

        BarSide {
            anchors.left: parent.left
            anchors.leftMargin: 18

            LauncherButton {
                onClicked: Popups.toggle(appLauncher)
            }

            Item {
                width: workspaces.width + 12
                height: parent.height

                WorkspaceList {
                    id: workspaces
                    anchors.centerIn: parent
                    barScreen: barWindow.screen
                }
            }

            UiText {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 320)
                rightPadding: 8
                text: Applications.focusedName || "Desktop"
                textFormat: Text.PlainText
                color: Theme.wallpaperText
                font.pixelSize: Tokens.fontLarge
                font.weight: Tokens.weightStrong
                elide: Text.ElideRight
            }

            BarButton {
                label: "Apps"
                onClicked: Popups.toggle(appLauncher)
            }

            BarButton {
                label: "Files"
                onClicked: root.openLauncher("/")
            }
        }

        StatusTray {
            id: statusTray
            anchors.right: parent.right
            anchors.rightMargin: 18
            openPanel: controlCenter.open ? controlCenter.page : ""
            onPanelRequested: function(panel) { Popups.toggle(controlCenter, panel); }
        }
    }

    ControlCenter {
        id: controlCenter
        anchorWindow: barWindow
    }

    CalendarPanel {
        id: calendarPanel
        anchorWindow: barWindow
    }

    AppLauncher {
        id: appLauncher
        anchorWindow: barWindow
    }
}
