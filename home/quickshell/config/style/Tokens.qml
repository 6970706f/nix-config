pragma Singleton

import Quickshell
import QtQuick

// Sizes and strengths shared across the shell. A value is a token when several components use
// it; a size that belongs to one component is a named property at the top of that file.
// Layout spacing (margins, gaps) stays local: it describes one layout, not the visual language.
Singleton {
    // type scale, in pixels
    readonly property int fontTiny: 10
    readonly property int fontCaption: 11
    readonly property int fontSmall: 12 // secondary lines
    readonly property int fontBody: 13
    readonly property int fontDefault: 14 // UiText
    readonly property int fontLarge: 15 // the bar
    readonly property int fontXLarge: 16
    readonly property int fontTitle: 17 // panel headers
    readonly property int fontHeadline: 20
    readonly property int fontGlyph: 22 // large glyphs in tiles
    readonly property int fontDisplaySmall: 26
    readonly property int fontDisplay: 30 // big readouts: the clock, CPU/memory percent, pairing code

    // Font.Bold would get a synthetic emboldening on top of Lexend's own bold, so the heaviest
    // weight the shell uses is semibold
    readonly property int weightRegular: Font.Normal
    readonly property int weightMedium: Font.Medium // titles, labels, buttons
    readonly property int weightStrong: Font.DemiBold // clocks, page titles, the focused app

    readonly property int iconSize: 20 // Icon's default glyph size
    readonly property int iconSmall: 16
    readonly property int iconBar: 19 // the bar and round buttons

    // corners, from the outside in: what sits inside a rounded surface is rounder the closer it
    // is to its edge. Pills and round buttons use half their own height instead
    readonly property int radiusDialog: 28
    readonly property int radiusPanel: 26 // panels, the open notch, windows
    readonly property int radiusSheet: 20 // floating cards: launcher results, toasts
    readonly property int radiusTile: 19 // tiles and drawers
    readonly property int radiusCard: 18
    readonly property int radiusRow: 14 // list rows
    readonly property int radiusField: 12 // text fields, menu items
    readonly property int radiusControl: 10 // bar buttons
    readonly property int radiusIcon: 9 // app icons
    readonly property int radiusSmall: 7

    // the bar, and the notch at rest: windows start right below both
    readonly property int barHeight: 34

    readonly property int borderWidth: 1
    readonly property int panelPadding: 18
    readonly property int rowHeight: 46

    // motion, in ms: everything uses one of these two and the one curve (components/MoveAnimation,
    // FadeAnimation, ColorFade)
    readonly property int durationFast: 70 // hover, color, opacity
    readonly property int durationMove: 130 // open, close, move
    readonly property var ease: [0.2, 0.9, 0.25, 1, 1, 1]

    // strengths
    readonly property real disabledOpacity: 0.5
    readonly property real pressedScale: 0.96
}
