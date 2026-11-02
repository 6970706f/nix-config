import Quickshell
import QtQuick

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

    onVisibleChanged: BarPopups.track(popup)
}
