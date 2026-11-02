import Quickshell
import QtQuick

// A popup dropped from the bar: centered under its module, kept on screen, and hidden by the
// native popup grab on an outside click, which also releases focus.
PopupWindow {
    id: popup

    property var anchorWindow: null
    property var anchorItem: null

    color: "transparent"
    visible: false

    anchor.window: popup.anchorWindow
    anchor.rect.x: popup.panelLeft
    anchor.rect.y: popup.anchorWindow ? popup.anchorWindow.height : 34
    grabFocus: true

    readonly property int panelLeft: {
        if (!popup.anchorItem || !popup.anchorWindow)
            return 0;

        // Re-read the anchor on open: bar tabs shift as their content changes.
        popup.visible;
        const point = popup.anchorItem.mapToItem(popup.anchorWindow.contentItem, 0, 0);
        const maximumX = Math.max(0, popup.anchorWindow.width - popup.width);
        return Math.max(0, Math.min(
            point.x + popup.anchorItem.width / 2 - popup.width / 2,
            maximumX
        ));
    }

    function closePanel() {
        visible = false;
    }

    // Also runs when the grab hides the popup, without closePanel().
    onVisibleChanged: BarPopups.track(popup)
}
