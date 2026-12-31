import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.components

// The dark gradient over the top of the wallpaper that the bar's white text needs. A surface of
// its own, below the windows, so it never darkens one of them.
PanelWindow {
    id: root

    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: gradient.implicitHeight
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "quickshell:shade"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    WallpaperGradient {
        id: gradient
        width: parent.width
    }
}
