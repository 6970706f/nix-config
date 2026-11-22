import Quickshell.Hyprland
import QtQuick
import qs.components
import qs.core
import qs.style

// Workspaces as dashes: a short muted one per occupied workspace, a long one for the active,
// a dot over an urgent one. Hovering shows the workspace's name above its dash.
Row {
    id: root

    required property var barScreen

    readonly property int dashShort: 8
    readonly property int dashLong: 22

    // this bar's Hyprland monitor. monitorFor() is a plain call the binding can't follow, and at
    // startup it runs before Hyprland has listed its monitors (returning null); reading the
    // list makes the binding run again once the monitors arrive or change
    readonly property var barMonitor: {
        Hyprland.monitors.values;
        return Hyprland.monitorFor(root.barScreen);
    }

    Repeater {
        model: Hyprland.workspaces

        delegate: Item {
            id: workspaceItem

            required property var modelData
            readonly property bool isActive: modelData.active
            readonly property bool isUrgent: modelData.urgent && !modelData.active
            readonly property bool hovered: workspaceMouse.containsMouse

            visible: modelData.monitor !== null
                && modelData.monitor !== undefined
                && root.barMonitor !== null
                && modelData.monitor.name === root.barMonitor.name
                && (modelData.active || modelData.urgent || modelData.toplevels.values.length > 0)
            width: visible ? dash.width + 10 : 0
            height: Tokens.tabHeight

            UiText {
                anchors.horizontalCenter: dash.horizontalCenter
                anchors.bottom: dash.top
                anchors.bottomMargin: 3
                visible: workspaceItem.hovered
                text: workspaceItem.modelData.name
                color: Theme.secondaryText
                font.pixelSize: Tokens.fontTiny
            }

            Rectangle {
                anchors.horizontalCenter: dash.horizontalCenter
                anchors.bottom: dash.top
                anchors.bottomMargin: 4
                visible: workspaceItem.isUrgent && !workspaceItem.hovered
                width: 3
                height: 3
                color: Theme.error
            }

            Rectangle {
                id: dash
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 2
                width: workspaceItem.isActive ? root.dashLong : root.dashShort
                height: Tokens.accentStrip
                color: {
                    if (workspaceItem.isActive)
                        return Theme.text;
                    if (workspaceItem.isUrgent)
                        return Theme.error;
                    return workspaceItem.hovered ? Theme.secondaryText : Theme.mutedText;
                }

                Behavior on width {
                    NumberAnimation {
                        duration: Tokens.durationSlide
                        easing.type: Easing.OutCubic
                    }
                }
            }

            MouseArea {
                id: workspaceMouse
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                onClicked: {
                    Popups.closeActive();
                    workspaceItem.modelData.activate();
                }
            }
        }
    }
}
