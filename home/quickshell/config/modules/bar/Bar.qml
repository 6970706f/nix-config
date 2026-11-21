import Quickshell
import QtQuick
import qs.core
import qs.modules.controlcenter
import qs.modules.launcher
import qs.modules.panels
import qs.style

// One screen's bar and the popups anchored to it. The popups register with Screens, so IPC
// and keyboard actions open the ones on the focused monitor.
PanelWindow {
    id: barWindow

    required property var modelData
    screen: modelData

    readonly property string screenName: barWindow.modelData ? barWindow.modelData.name : ""

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: Tokens.barHeight
    exclusiveZone: Tokens.barHeight
    color: Theme.background

    Component.onCompleted: {
        Screens.register(barWindow.screenName, "launcher", appLauncher);
        Screens.register(barWindow.screenName, "controlCenter", controlCenter);
        Screens.register(barWindow.screenName, "calendar", calendarPanel);
    }

    Component.onDestruction: {
        Screens.unregister(barWindow.screenName, "launcher", appLauncher);
        Screens.unregister(barWindow.screenName, "controlCenter", controlCenter);
        Screens.unregister(barWindow.screenName, "calendar", calendarPanel);
    }

    // the popup overlays start below the bar, so a click on its empty parts closes them here
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: Popups.closeActive()
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: Tokens.borderWidth
        color: Theme.border
    }

    BarTab {
        id: leftTab
        anchors.left: parent.left
        anchors.top: parent.top
        rightEdge: true

        LauncherButton {
            onClicked: Popups.toggle(appLauncher)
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
            onClicked: Popups.toggle(calendarPanel)
        }
    }

    StatusTray {
        id: statusTray
        anchors.right: parent.right
        anchors.top: parent.top
        open: controlCenter.visible
        onClicked: Popups.toggle(controlCenter)
    }

    ControlCenter {
        id: controlCenter
        anchorWindow: barWindow
        anchorItem: statusTray
    }

    CalendarPanel {
        id: calendarPanel
        anchorWindow: barWindow
        anchorItem: clockButton
    }

    AppLauncher {
        id: appLauncher
        anchorWindow: barWindow
    }
}
