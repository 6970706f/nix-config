import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import qs.components
import qs.core
import qs.services
import qs.style

// Notifications stacked in the top right corner, for notifications.position "corner"; by default
// they show in the notch instead (modules/notch). A click dismisses one.
Scope {
    id: root

    readonly property int cardWidth: 370
    readonly property int cardPadding: 14
    readonly property int shadowMargin: 40 // room for the shadow around the cards

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: popupWindow

            required property var modelData
            screen: modelData

            // they follow the focused monitor
            readonly property bool active: popupWindow.modelData.name === Screens.focusedName

            anchors {
                top: true
                right: true
                bottom: true
            }
            margins.top: Tokens.barHeight + 10 - root.shadowMargin
            implicitWidth: root.cardWidth + root.shadowMargin + 14
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            visible: popupWindow.active && NotificationService.popups.length > 0

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:notifications"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            mask: Region { item: cards }

            Column {
                id: cards
                x: root.shadowMargin
                y: root.shadowMargin
                width: root.cardWidth
                spacing: 8

                Repeater {
                    model: ScriptModel {
                        objectProp: "key"
                        values: popupWindow.active ? NotificationService.popups : []
                    }

                    delegate: Item {
                        id: popupItem

                        required property var modelData

                        width: cards.width
                        height: card.implicitHeight + root.cardPadding * 2

                        transform: Translate {
                            id: slide
                        }

                        MoveAnimation {
                            target: slide
                            property: "x"
                            from: root.cardWidth
                            to: 0
                            running: true
                        }

                        RectangularShadow {
                            anchors.fill: background
                            radius: background.radius
                            blur: 40
                            offset.y: 12
                            color: Theme.shadow
                        }

                        Rectangle {
                            id: background
                            anchors.fill: parent
                            radius: Tokens.radiusSheet
                            color: Theme.background
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: NotificationService.hidePopup(popupItem.modelData)
                        }

                        NotificationCard {
                            id: card
                            x: root.cardPadding
                            y: root.cardPadding
                            width: parent.width - root.cardPadding * 2
                            entry: popupItem.modelData
                            showTime: false
                            onCloseRequested: NotificationService.hidePopup(popupItem.modelData)
                            onHoveredChanged: popupItem.modelData.hovered = hovered
                        }
                    }
                }
            }
        }
    }
}
