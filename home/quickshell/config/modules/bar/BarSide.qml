import QtQuick
import QtQuick.Effects
import qs.style

// One end of the bar: a row with the shadow that keeps it readable over any wallpaper.
Row {
    height: Tokens.barHeight
    spacing: 4

    layer.enabled: true
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: Theme.wallpaperTextShadow
        shadowBlur: 0.25
        shadowVerticalOffset: 1
        autoPaddingEnabled: true
    }
}
