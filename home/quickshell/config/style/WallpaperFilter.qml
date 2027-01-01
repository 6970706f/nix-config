pragma Singleton

import Quickshell
import QtQuick
import qs.config

// The black and white wallpaper: how strong it is, and whether it's on. awww gets a gray copy
// made with these values (scripts/wallpaper-gray) and the pictures the shell draws itself get
// them from components/WallpaperEffect, so both look the same.
Singleton {
    id: root

    // ADJUST HERE, for each theme. From -1 to 1, and 0 leaves the picture as it is.
    // brightness: above 0 is lighter, below 0 is darker
    // contrast: below 0 is softer, with lighter blacks and darker whites
    // In the dark theme, a brightness below half of the contrast turns the shadows solid black.
    readonly property var adjustments: ({
        dark: { brightness: -0.10, contrast: -0.20 },
        light: { brightness: 0.08, contrast: -0.20 }
    })

    readonly property bool enabled: Settings.values["wallpaper.blackAndWhite"]

    // the values of a theme as text, "brightness,contrast,size", which names the folder of its
    // copies: with other values, or a monitor of another size, they are made again
    readonly property var looks: Object.keys(root.adjustments).map(root.lookOf)
    readonly property string look: root.enabled ? root.lookOf(Theme.mode) : "" // empty: the original

    function lookOf(mode) {
        return [root.adjustments[mode].brightness, root.adjustments[mode].contrast, Host.largestMonitor].join(",");
    }

    // what WallpaperEffect follows
    readonly property bool active: root.saturation < 0
    property real saturation: root.enabled ? -1 : 0
    property real brightness: root.enabled ? root.adjustments[Theme.mode].brightness : 0
    property real contrast: root.enabled ? root.adjustments[Theme.mode].contrast : 0

    component Change: NumberAnimation {
        duration: Tokens.durationMove
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Tokens.ease
    }

    Behavior on saturation { Change {} }
    Behavior on brightness { Change {} }
    Behavior on contrast { Change {} }
}
