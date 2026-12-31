import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.style

// A transparent layer below the bar, like the launcher's overlay, that holds the panel under its bar item.
// Clicking outside the panel closes it. There's no compositor popup grab, so another surface
// taking focus for a moment (slurp for a screenshot, say) doesn't close it.
PanelWindow {
    id: popup

    property var anchorWindow: null
    property var anchorItem: null
    property int panelWidth: 0
    property int panelHeight: 0
    property bool centered: false // under the notch instead of under anchorItem

    // children go into the panel, so anchors.fill: parent fills the panel and not the screen
    default property alias content: panel.data

    screen: popup.anchorWindow ? popup.anchorWindow.screen : null
    visible: false
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    // leaves the bar uncovered, so its buttons still switch between popups
    margins.top: popup.anchorWindow ? popup.anchorWindow.height : Tokens.barHeight
    exclusionMode: ExclusionMode.Ignore

    // Top like the bar, so notification popups on Overlay stay above and clickable
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell:popup"
    WlrLayershell.keyboardFocus: popup.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property int panelLeft: {
        if (popup.centered)
            return Math.round((popup.width - popup.panelWidth) / 2);
        if (!popup.anchorItem || !popup.anchorWindow)
            return 0;

        popup.visible;
        const point = popup.anchorItem.mapToItem(popup.anchorWindow.contentItem, 0, 0);
        const maximumX = Math.max(0, popup.anchorWindow.width - popup.panelWidth);
        return Math.max(0, Math.min(
            point.x + popup.anchorItem.width / 2 - popup.panelWidth / 2,
            maximumX
        ));
    }

    function closePanel() {
        visible = false;
    }

    onVisibleChanged: Popups.track(popup)

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: popup.closePanel()
    }

    Item {
        id: panel
        x: popup.panelLeft
        width: popup.panelWidth
        height: popup.panelHeight

        // swallows clicks on the panel so they don't reach the close area
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }
    }
}
