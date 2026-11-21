pragma Singleton

import Quickshell
import QtQuick

// Sizes and strengths shared across the shell. A value is a token when several components use
// it; a size that belongs to one component is a named property at the top of that file.
// Layout spacing (margins, gaps) stays local: it describes one layout, not the visual language.
Singleton {
    // type scale, in pixels
    readonly property int fontTiny: 9
    readonly property int fontCaption: 10
    readonly property int fontSmall: 11
    readonly property int fontBody: 12
    readonly property int fontDefault: 13 // UiText
    readonly property int fontMedium: 14
    readonly property int fontLarge: 15
    readonly property int fontXLarge: 16
    readonly property int fontTitle: 18 // panel headers, selector titles
    readonly property int fontHeadline: 20
    readonly property int fontGlyph: 22 // large glyphs in tiles
    readonly property int fontDisplaySmall: 24
    readonly property int fontDisplay: 30 // big readouts: CPU/memory percent, pairing code

    readonly property int iconSize: 16 // Icon's default glyph size

    // bar
    readonly property int barHeight: 30
    readonly property int tabHeight: 29

    // lines: every outline is a square 1px stroke; panels carry a 2px accent strip on top
    readonly property int borderWidth: 1
    readonly property int accentStrip: 2

    // motion, in ms. The shell is mostly still; these are the few transitions it has
    readonly property int durationFade: 200 // show/hide fades
    readonly property int durationSlide: 90 // content following input
    readonly property int durationPop: 120 // an element appearing in place

    // strengths
    readonly property real disabledOpacity: 0.45
    readonly property real selectedTint: 0.14 // accent wash behind an active/connected item
    readonly property real hoverTint: 0.22 // the same wash, hovered
}
