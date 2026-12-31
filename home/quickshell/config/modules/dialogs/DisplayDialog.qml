import QtQuick
import Quickshell
import qs.components
import qs.services
import qs.style

// Asks whether a new display mode can stay. Without an answer the service goes back by itself.
DialogWindow {
    id: root

    readonly property var change: Displays.pending

    screen: Quickshell.screens.find(function(screen) {
        return root.change && screen.name === root.change.monitor;
    }) || Quickshell.screens[0]
    glyph: Icons.monitor
    title: "Keep these settings?"
    message: {
        if (!root.change)
            return "";
        const mode = root.change.next;
        return Displays.sizeLabel(mode) + ", " + Math.round(mode.refresh) + " Hz, "
            + Math.round(mode.scale * 100) + "% scale. With no answer, the display goes back in "
            + Displays.secondsLeft + " s.";
    }
    cancelLabel: "Revert"
    acceptLabel: "Keep"

    onCancelled: Displays.revert()
    onAccepted: Displays.keep()

    Item {
        width: 1
        height: 2
    }

    MeterBar {
        width: parent.width
        value: Displays.secondsLeft / Displays.confirmSeconds
    }
}
