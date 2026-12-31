import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.components
import qs.style

// A panel below the bar: under the notch, or with `side` against the right edge of the screen,
// joined to it by inward curves. Clicking outside closes it. There's no compositor popup grab,
// so another surface taking focus for a moment (slurp for a screenshot, say) doesn't.
//
// `open` is the state; the window stays mapped a little longer, while the panel leaves.
PanelWindow {
    id: popup

    property var anchorWindow: null
    property bool open: false
    property bool side: false
    property int panelWidth: 0
    property int panelHeight: 0

    // a panel in the middle would touch the notch, which is as tall as the bar
    readonly property int panelTop: Tokens.barHeight + (popup.side ? 0 : 8)
    // what a panel can take before it has to scroll
    readonly property int maximumHeight: Math.max(200, popup.height - popup.panelTop - 36)

    // children go into the panel, so anchors.fill: parent fills the panel and not the screen
    default property alias content: body.data

    property real progress: popup.open ? 1 : 0
    Behavior on progress { MoveAnimation {} }

    screen: popup.anchorWindow ? popup.anchorWindow.screen : null
    visible: popup.open || popup.progress > 0
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore

    // the bar stays clickable, so its buttons still switch between panels; and nothing is once
    // the panel is on its way out
    mask: Region {
        y: Tokens.barHeight
        width: popup.open ? popup.width : 0
        height: popup.open ? popup.height - Tokens.barHeight : 0
    }

    // Top like the bar, so notifications on Overlay stay above and clickable
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell:popup"
    WlrLayershell.keyboardFocus: popup.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    function closePanel() {
        popup.open = false;
    }

    onOpenChanged: Popups.track(popup, popup.open)

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: popup.closePanel()
    }

    Item {
        id: panel
        x: popup.side
            ? popup.width - popup.panelWidth * (1 - 1.05 * (1 - popup.progress))
            : Math.round((popup.width - popup.panelWidth) / 2)
        y: popup.panelTop - (popup.side ? 0 : 10 * (1 - popup.progress))
        width: popup.panelWidth
        height: popup.panelHeight
        opacity: popup.side ? 1 : popup.progress

        // swallows clicks on the panel so they don't reach the close area
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.background
            topLeftRadius: Tokens.radiusPanel
            bottomLeftRadius: Tokens.radiusPanel
            topRightRadius: popup.side ? 0 : Tokens.radiusPanel
            bottomRightRadius: popup.side ? 0 : Tokens.radiusPanel
        }

        ConcaveCorner {
            visible: popup.side
            anchors.right: parent.right
            anchors.bottom: parent.top
            flipY: true
        }

        ConcaveCorner {
            visible: popup.side
            anchors.right: parent.right
            anchors.top: parent.bottom
        }

        Item {
            id: body
            anchors.fill: parent
        }
    }
}
