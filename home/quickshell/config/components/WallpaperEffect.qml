import QtQuick.Effects
import qs.style

// Black and white for a wallpaper the shell draws, while that's on (style/WallpaperFilter).
// On an Image: layer.enabled: WallpaperFilter.active; layer.effect: WallpaperEffect {}
MultiEffect {
    autoPaddingEnabled: false
    saturation: WallpaperFilter.saturation
    brightness: WallpaperFilter.brightness
    contrast: WallpaperFilter.contrast
}
