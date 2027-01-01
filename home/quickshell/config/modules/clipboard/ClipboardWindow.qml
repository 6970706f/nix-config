import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.components
import qs.core
import qs.style

// What was copied before: a field that searches it over the list and its preview, on the focused
// monitor. The keys are read here, by the field, which always has the focus. It's one of the
// surfaces of core/Popups, so opening another one closes it.
PanelWindow {
    id: root

    readonly property int fieldHeight: 56

    screen: Screens.focusedScreen
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:clipboard"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    property real progress: 0
    Behavior on progress { MoveAnimation {} }

    Component.onCompleted: {
        Popups.track(root, true);
        root.progress = 1;
        searchInput.forceActiveFocus();
    }
    Component.onDestruction: Popups.track(root, false)

    // called by Popups too
    function closePanel() {
        Windows.clipboardOpen = false;
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: root.closePanel()
    }

    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(980, root.width - 24)
        // where the launcher is
        y: Math.round(root.height * 0.21) - 14 * (1 - root.progress)
        height: root.height - y
        opacity: root.progress

        FloatingSurface {
            id: field
            width: parent.width
            height: root.fieldHeight
            radius: height / 2

            Icon {
                id: fieldIcon
                x: 20
                anchors.verticalCenter: parent.verticalCenter
                text: Icons.search
            }

            TextInput {
                id: searchInput
                anchors.left: fieldIcon.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.rightMargin: 20
                height: parent.height
                color: Theme.text
                selectionColor: Theme.accent
                selectedTextColor: Theme.accentText
                font.family: Theme.fontFamily
                font.pixelSize: Tokens.fontHeadline
                renderType: Text.NativeRendering
                verticalAlignment: TextInput.AlignVCenter
                focus: true
                selectByMouse: true
                clip: true

                Keys.onPressed: function(event) {
                    const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                    event.accepted = true;
                    switch (event.key) {
                    case Qt.Key_Escape: root.closePanel(); return;
                    case Qt.Key_Return:
                    case Qt.Key_Enter: selector.applySelected(); return;
                    case Qt.Key_Delete: selector.deleteSelected(); return;
                    case Qt.Key_Down:
                    case Qt.Key_Tab: selector.moveSelection(1); return;
                    case Qt.Key_Up:
                    case Qt.Key_Backtab: selector.moveSelection(-1); return;
                    }
                    if (ctrl && (event.key === Qt.Key_N || event.key === Qt.Key_J))
                        selector.moveSelection(1);
                    else if (ctrl && (event.key === Qt.Key_P || event.key === Qt.Key_K))
                        selector.moveSelection(-1);
                    else
                        event.accepted = false;
                }

                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: searchInput.text.length === 0
                    text: "Search the clipboard"
                    color: Theme.secondaryText
                    font.pixelSize: Tokens.fontHeadline
                }
            }
        }

        FloatingSurface {
            y: root.fieldHeight + 10
            width: parent.width
            height: Math.min(560, root.height * 0.79 - 100)
            radius: Tokens.radiusSheet

            ClipboardSelector {
                id: selector
                anchors.fill: parent
                anchors.margins: 16
                filterText: searchInput.text
                onCopied: root.closePanel()
            }
        }
    }
}
