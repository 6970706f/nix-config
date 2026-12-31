import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.style

// The dark gradient over the top of the wallpaper that the bar's white text needs. A surface of
// its own, below the windows, so it never darkens one of them.
PanelWindow {
    id: root

    readonly property int shadeHeight: 90

    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: root.shadeHeight
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "quickshell:shade"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.wallpaperShade }
            GradientStop { position: 1; color: Theme.tint(Theme.wallpaperShade, 0) }
        }
    }
}
