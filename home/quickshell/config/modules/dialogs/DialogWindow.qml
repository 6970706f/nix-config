import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.components
import qs.style

// A question in the middle of a screen, over everything else, with the safe answer focused.
// Escape and a click outside give that answer too.
PanelWindow {
    id: root

    property string glyph: ""
    property string title: ""
    property string message: ""
    property string cancelLabel: "Cancel"
    property string acceptLabel: "OK"
    property bool busy: false
    default property alias content: extra.data

    signal cancelled()
    signal accepted()

    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:dialog"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    property real progress: 0
    Behavior on progress { MoveAnimation {} }
    Component.onCompleted: {
        root.progress = 1;
        // the content only gets its window after this
        Qt.callLater(function() { cancelButton.forceActiveFocus(); });
    }

    // "cancel", "accept" or "" (for the tests, through IPC)
    readonly property string focusedAnswer: cancelButton.activeFocus ? "cancel" : (acceptButton.activeFocus ? "accept" : "")

    Rectangle {
        anchors.fill: parent
        color: Theme.scrim
        opacity: root.progress

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: if (!root.busy) root.cancelled()
        }
    }

    Rectangle {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: height * 0.06 * (1 - root.progress)
        width: Math.min(420, parent.width - 28)
        height: content.implicitHeight + content.padding * 2
        radius: Tokens.radiusDialog
        color: Theme.background
        border.width: Tokens.borderWidth
        border.color: Theme.line
        opacity: root.progress
        scale: 0.96 + 0.04 * root.progress

        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: content

            readonly property int padding: 26

            x: padding
            y: padding
            width: parent.width - padding * 2
            spacing: 8

            Keys.onEscapePressed: if (!root.busy) root.cancelled()

            Rectangle {
                width: 56
                height: 56
                radius: 28
                color: Theme.accent

                Icon {
                    anchors.centerIn: parent
                    text: root.glyph
                    color: Theme.accentText
                    font.pixelSize: 28
                }
            }

            UiText {
                width: parent.width
                topPadding: 6
                text: root.title
                font.pixelSize: Tokens.fontHeadline + 1
                font.weight: Tokens.weightStrong
                wrapMode: Text.Wrap
            }

            UiText {
                width: parent.width
                text: root.message
                color: Theme.secondaryText
                lineHeight: 1.2
                wrapMode: Text.Wrap
            }

            Column {
                id: extra
                width: parent.width
                spacing: 8
            }

            Row {
                id: answers
                width: parent.width
                topPadding: 8
                spacing: 8

                SoftButton {
                    id: cancelButton
                    width: (answers.width - answers.spacing) / 2
                    implicitHeight: 42
                    fontSize: Tokens.fontDefault
                    label: root.cancelLabel
                    enabled: !root.busy
                    onClicked: root.cancelled()
                    KeyNavigation.right: acceptButton
                    KeyNavigation.tab: acceptButton
                }

                SoftButton {
                    id: acceptButton
                    width: cancelButton.width
                    implicitHeight: 42
                    fontSize: Tokens.fontDefault
                    variant: "accent"
                    label: root.acceptLabel
                    enabled: !root.busy
                    onClicked: root.accepted()
                    KeyNavigation.left: cancelButton
                    KeyNavigation.tab: cancelButton
                }
            }
        }
    }
}
