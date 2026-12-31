import QtQuick
import QtQuick.Effects
import qs.components
import qs.services
import qs.style

// A screen's wallpaper, blurred and darkened. Nothing of it shows until the picture is there, so
// the lock never waits for it: the surface's own color is what's below.
Item {
    id: root

    property string screenName: ""
    readonly property bool ready: picture.status === Image.Ready

    readonly property int bleed: 96 // the blur fades out towards the edges of the picture
    readonly property real shade: 0.55 // enough for small white text over a white picture

    // small on purpose: it's about to be blurred, and one per screen stays in memory
    component Picture: Image {
        property string screenName: ""

        source: Wallpapers.url(Wallpapers.current[screenName])
        sourceSize.width: 640
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    opacity: root.ready ? 1 : 0

    Behavior on opacity { FadeAnimation {} }

    // as a layer, so it's blurred once and not again on every key
    Item {
        anchors.fill: parent
        layer.enabled: true

        Picture {
            id: picture
            anchors.fill: parent
            anchors.margins: -root.bleed
            screenName: root.screenName
            visible: false
        }

        MultiEffect {
            anchors.fill: picture
            source: picture
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1
            blurMax: 64
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.tint(Theme.scrim, root.shade)
    }

    WallpaperGradient {
        width: parent.width
    }
}
