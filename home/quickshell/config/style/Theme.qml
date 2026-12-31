pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.config

// The palette of the current mode and the typeface. Sizes, spacing and motion are in Tokens,
// glyphs in Icons.
Singleton {
    id: theme

    // mirror of the theme manager's global mode; changing it goes through theme-core
    property string mode: Host.theme.defaultMode
    readonly property bool dark: theme.mode !== "light"
    property bool stateMissing: false
    // home/theme/themes/<mode>.json
    readonly property var palette: Host.theme.palettes[theme.mode]

    readonly property color background: theme.palette.background
    readonly property color surface: theme.palette.surface
    readonly property color foreground: theme.palette.foreground

    readonly property color text: theme.palette.text
    readonly property color secondaryText: theme.palette.secondaryText
    readonly property color mutedText: theme.palette.mutedText
    readonly property color accentText: theme.palette.accentText
    // secondary text on a selected (accent) item
    readonly property color accentSecondaryText: tint(theme.accentText, 0.68)

    readonly property color border: theme.palette.border
    // small filled pieces that sit on a surface: meter tracks, badges, artwork placeholders
    readonly property color raised: theme.palette.raised
    readonly property color hover: theme.palette.hover
    readonly property color selected: theme.palette.selected
    // fills, by depth: a card on the background, the same hovered, a control on a card
    readonly property color card: theme.palette.card
    readonly property color cardHover: theme.palette.cardHover
    readonly property color control: theme.palette.control
    // hairlines: separators and the outline of floating windows
    readonly property color line: tint(theme.foreground, 0.14)

    readonly property color accent: theme.palette.accent

    readonly property color error: theme.palette.error
    readonly property color warning: theme.palette.warning
    readonly property color success: theme.palette.success

    // the bar and the carousel sit on the wallpaper, not on a surface: white in both modes, over
    // a dark gradient
    readonly property color scrim: Qt.rgba(0, 0, 0, 0.45) // behind a dialog
    readonly property color wallpaperText: "#ffffff"
    readonly property color wallpaperHover: tint(theme.wallpaperText, 0.15)
    readonly property color wallpaperShade: Qt.rgba(0, 0, 0, 0.43)
    readonly property color wallpaperTextShadow: Qt.rgba(0, 0, 0, 0.45)

    readonly property color shadow: Qt.rgba(0, 0, 0, theme.dark ? 0.53 : 0.27)

    readonly property string fontFamily: Host.textFont
    readonly property string iconFont: Host.iconFont

    function tint(color, alpha) {
        return Qt.rgba(color.r, color.g, color.b, alpha);
    }

    // hover state for a solid accent fill: pulls it towards the background
    function accentHover(color) {
        return Qt.tint(color, tint(theme.background, 0.18));
    }

    function levelColor(percent, normalColor) {
        if (percent >= 90)
            return theme.error;
        return percent >= 70 ? theme.warning : normalColor;
    }

    // the mode only changes here once theme-core has written it, so the shell never
    // disagrees with the other apps; its report goes to the theme manager's log
    function setMode(next) {
        if (Host.theme.palettes[next] === undefined)
            return;
        Quickshell.execDetached([Quickshell.shellPath("scripts/theme-core"), "set", next]);
    }

    function toggle() {
        Quickshell.execDetached([Quickshell.shellPath("scripts/theme-core"), "toggle"]);
    }

    function readState() {
        const saved = String(stateFile.text()).trim();
        theme.mode = Host.theme.palettes[saved] !== undefined ? saved : Host.theme.defaultMode;
    }

    // blocking load, so the first frame already uses the saved mode instead of flashing dark
    FileView {
        id: stateFile
        path: Host.theme.stateFile
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            theme.stateMissing = false;
            theme.readState();
        }
        onLoadFailed: {
            theme.stateMissing = true;
            theme.mode = Host.theme.defaultMode;
        }
    }

    // a file that doesn't exist yet can't be watched: look again until theme-core creates it
    Timer {
        interval: 2000
        repeat: true
        running: theme.stateMissing
        onTriggered: stateFile.reload()
    }
}
