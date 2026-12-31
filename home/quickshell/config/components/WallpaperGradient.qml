import QtQuick
import qs.style

// The dark gradient over the top of a wallpaper that the bar's white text needs.
Rectangle {
    implicitHeight: 90
    gradient: Gradient {
        GradientStop { position: 0; color: Theme.wallpaperShade }
        GradientStop { position: 1; color: Theme.tint(Theme.wallpaperShade, 0) }
    }
}
