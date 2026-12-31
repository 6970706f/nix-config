import QtQuick
import qs.components
import qs.services
import qs.style

UiText {
    text: Clock.time
    font.pixelSize: Tokens.fontLarge
    font.weight: Tokens.weightMedium
    font.letterSpacing: 0.6
    font.features: ({ tnum: 1 })
}
