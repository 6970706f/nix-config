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
            readonly property bool hovered: workspaceMouse.containsMouse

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
