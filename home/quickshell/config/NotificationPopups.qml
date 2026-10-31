import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick

// Pop-ups stack in the bottom right corner of the focused screen.
Scope {
    id: root

    readonly property int cardWidth: 360
    readonly property int cardPadding: 12
    readonly property int cardSpacing: 8

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: popupWindow

            required property var modelData
            screen: modelData

            readonly property bool active: {
                const monitor = Hyprland.focusedMonitor;
                return monitor
                    ? monitor.name === popupWindow.modelData.name
                    : popupWindow.modelData === Quickshell.screens[0];
            }
            readonly property bool hasPopups: active && NotificationService.popups.length > 0

            // The window spans the screen's height; only the cards take input.
            anchors {
                top: true
                right: true
                bottom: true
            }
            margins.top: Theme.barHeight + 8
            margins.right: 8
            margins.bottom: 8
            implicitWidth: root.cardWidth
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            visible: hasPopups

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:notifications"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            mask: Region { item: inputArea }

            Item {
                id: inputArea
                y: popupWindow.height - height
                width: root.cardWidth
                height: popupList.contentHeight
            }

            ListView {
                id: popupList
                anchors.fill: parent
                interactive: false
                verticalLayoutDirection: ListView.BottomToTop
                spacing: root.cardSpacing
                model: ScriptModel {
                    objectProp: "key"
                    values: popupWindow.active ? NotificationService.popups : []
                }

                delegate: Item {
                    id: popupItem

                    required property var modelData

                    width: popupList.width
                    height: card.implicitHeight + root.cardPadding * 2

                    PanelSurface {
                        padding: root.cardPadding
                        accent: popupItem.modelData.critical ? Theme.love : Theme.iris

                        NotificationCard {
                            id: card
                            entry: popupItem.modelData
                            onCloseRequested: NotificationService.hidePopup(popupItem.modelData)
                            onPlainClicked: NotificationService.hidePopup(popupItem.modelData)
                            onHoveredChanged: popupItem.modelData.hovered = hovered
                        }
                    }
                }
            }
        }
    }
}
