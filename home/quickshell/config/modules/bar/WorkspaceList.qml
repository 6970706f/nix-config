import Quickshell.Hyprland
import QtQuick
import qs.components
import qs.core
import qs.style

Row {
    id: root

    required property var barScreen

    Repeater {
        model: Hyprland.workspaces

        delegate: Item {
            id: workspaceItem

            required property var modelData
            readonly property var targetMonitor: {
                settled;
                return Hyprland.monitorFor(root.barScreen);
            }
            readonly property bool isActive: modelData.active
            readonly property bool isUrgent: modelData.urgent && !modelData.active

            property bool settled: false

            Timer {
                running: true
                interval: 500
                onTriggered: workspaceItem.settled = true
            }

            visible: modelData.monitor !== null
                && modelData.monitor !== undefined
                && targetMonitor !== null
                && modelData.monitor.name === targetMonitor.name
                && (modelData.active || modelData.urgent || modelData.toplevels.values.length > 0)
            width: visible ? 26 : 0
            height: Tokens.tabHeight

            Rectangle {
                anchors.fill: parent
                color: {
                    if (workspaceItem.isActive)
                        return Theme.accent;
                    if (workspaceItem.isUrgent)
                        return Theme.error;
                    return workspaceMouse.containsMouse ? Theme.hover : "transparent";
                }
            }

            UiText {
                anchors.centerIn: parent
                text: workspaceItem.modelData.name
                color: workspaceItem.isActive || workspaceItem.isUrgent
                    ? Theme.accentText
                    : Theme.secondaryText
                font.pixelSize: Tokens.fontBody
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
