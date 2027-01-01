import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import qs.components
import qs.core
import qs.services
import qs.style

// Choosing the wallpaper: slanted pictures over a preview of the chosen one, covering the
// focused monitor. The preview is drawn here; the wallpaper itself only changes on Enter or on a
// click on the picture in the middle, and leaving with Escape changes nothing.
PanelWindow {
    id: root

    readonly property var items: Wallpapers.items
    readonly property var current: root.items[Windows.wallpaperIndex] || null
    readonly property string original: Wallpapers.current[root.screen ? root.screen.name : ""] || ""
    property string preview: root.original

    // the measures come from a 1920×1080 design and only shrink; a wider screen shows more
    // pictures at the sides
    readonly property real factor: Math.min(1, root.width / 1150, root.height / 720)
    readonly property real slant: 20.6 // degrees
    readonly property int reach: { // how many pictures fit on each side
        let distance = 0;
        while (distance < 40 && root.outerEdge(distance) * root.factor < root.width / 2 + 200)
            distance++;
        return distance;
    }

    screen: Screens.focusedScreen
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell:wallpaper"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    // gone as soon as one is chosen: the preview, already the new picture, would cover awww
    // bringing it in. It comes back if that fails, with the error
    property bool shown: false
    property real progress: root.shown && !(Wallpapers.applying && Wallpapers.announced) ? 1 : 0
    Behavior on progress { FadeAnimation {} }

    Component.onCompleted: {
        root.shown = true;
        root.selectOriginal();
        Wallpapers.refresh();
    }

    // widths, heights and positions by the distance from the middle
    function pictureWidth(distance) {
        if (distance < 2)
            return distance === 0 ? 600 : 172;
        return Math.max(92, 166 - 12 * (distance - 2));
    }

    function pictureHeight(distance) {
        return distance === 0 ? Wallpapers.thumbnailHeight : 384 - 27 * Math.min(6, distance - 1);
    }

    function outerEdge(distance) {
        if (distance < 2)
            return distance === 0 ? 300 : 378;
        let edge = 378;
        for (let i = 2; i <= distance; i++)
            edge += root.pictureWidth(i) + 7;
        return edge;
    }

    function selectOriginal() {
        const index = root.items.findIndex(function(item) { return item.path === root.original; });
        Windows.wallpaperIndex = Math.max(0, index);
    }

    // the folder and the current wallpaper are read again on opening; until something is chosen
    // the selection follows them
    property bool touched: false
    onItemsChanged: if (!root.touched) root.selectOriginal()
    onOriginalChanged: if (!root.touched) root.selectOriginal()

    function step(offset) {
        if (root.items.length === 0)
            return;
        root.touched = true;
        Windows.wallpaperIndex = (Windows.wallpaperIndex + offset + root.items.length) % root.items.length;
        previewDelay.restart();
    }

    function apply() {
        if (root.current)
            Wallpapers.apply(root.current.path);
    }

    Connections {
        target: Windows

        function onWallpaperStep(offset) {
            root.step(offset);
        }

        function onWallpaperApply() {
            root.apply();
        }
    }

    Connections {
        target: Wallpapers

        function onApplied() {
            Windows.wallpaperOpen = false;
        }
    }

    // going past several doesn't load each of them at full size
    Timer {
        id: previewDelay
        interval: 120
        onTriggered: if (root.touched && root.current) root.preview = root.current.path
    }

    Item {
        anchors.fill: parent
        opacity: root.progress
        focus: true

        Keys.onPressed: function(event) {
            event.accepted = true;
            switch (event.key) {
            case Qt.Key_Left:
            case Qt.Key_Up: root.step(-1); break;
            case Qt.Key_Right:
            case Qt.Key_Down: root.step(1); break;
            case Qt.Key_Return:
            case Qt.Key_Enter: root.apply(); break;
            case Qt.Key_Escape: Windows.wallpaperOpen = false; break;
            default: event.accepted = false;
            }
        }

        MouseArea {
            property real wheelAt: 0

            anchors.fill: parent
            onClicked: Windows.wallpaperOpen = false
            onWheel: function(wheel) {
                // a touchpad sends many small steps
                if (Date.now() - wheelAt < 70)
                    return;
                wheelAt = Date.now();
                root.step((wheel.angleDelta.y || wheel.angleDelta.x) < 0 ? 1 : -1);
            }
        }

        Image {
            anchors.fill: parent
            source: Wallpapers.url(root.preview)
            sourceSize: Qt.size(root.width, root.height)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            retainWhileLoading: true
            layer.enabled: WallpaperFilter.active
            layer.effect: WallpaperEffect {}
        }

        WallpaperGradient {
            width: parent.width
        }

        Repeater {
            model: root.items

            delegate: Item {
                id: picture

                required property var modelData
                required property int index

                readonly property int offset: picture.index - Windows.wallpaperIndex
                readonly property int distance: Math.abs(picture.offset)
                readonly property bool near: picture.distance <= root.reach
                readonly property bool chosen: picture.distance === 0
                // slightly beyond the slanted sides on both ends, so the picture itself is upright
                readonly property int bleed: 90
                readonly property real center: picture.chosen ? 0
                    : Math.sign(picture.offset) * (root.outerEdge(picture.distance) - root.pictureWidth(picture.distance) / 2)

                x: root.width / 2 + picture.center * root.factor - width / 2
                y: root.height / 2 - 10 * root.factor - height / 2
                z: 20 - picture.distance
                width: root.pictureWidth(picture.distance) * root.factor
                height: root.pictureHeight(picture.distance) * root.factor
                visible: picture.near

                Behavior on x { MoveAnimation {} }
                Behavior on width { MoveAnimation {} }
                Behavior on height { MoveAnimation {} }

                transform: Shear {
                    origin.x: picture.width / 2
                    origin.y: picture.height / 2
                    xAngle: -root.slant
                }

                RectangularShadow {
                    anchors.fill: parent
                    visible: picture.chosen
                    radius: Tokens.radiusField
                    blur: 60
                    offset.y: 20
                    color: Qt.rgba(0, 0, 0, 0.47)
                }

                ClippingRectangle {
                    anchors.fill: parent
                    radius: Tokens.radiusField
                    color: Theme.card
                    antialiasing: true

                    Image {
                        x: -picture.bleed
                        width: parent.width + picture.bleed * 2
                        height: parent.height
                        source: picture.near ? Wallpapers.thumbnailUrl(picture.modelData.path) : ""
                        // one size for every position, so moving never decodes again
                        sourceSize.height: Math.ceil(root.pictureHeight(0) * root.factor)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        retainWhileLoading: true
                        layer.enabled: WallpaperFilter.active
                        layer.effect: WallpaperEffect {}

                        transform: Shear {
                            origin.x: picture.width / 2 + picture.bleed
                            origin.y: picture.height / 2
                            xAngle: root.slant
                        }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: picture.chosen ? -2 : -1
                    radius: Tokens.radiusField + (picture.chosen ? 2 : 1)
                    color: "transparent"
                    antialiasing: true
                    border.width: picture.chosen ? 2 : 1
                    border.color: picture.chosen ? Theme.tint(Theme.wallpaperText, 0.85) : Qt.rgba(0, 0, 0, 0.2)
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (picture.chosen)
                            root.apply();
                        else
                            root.step(picture.offset);
                    }
                }
            }
        }

        // white on whatever the picture is, even white
        RectangularShadow {
            anchors.fill: name
            anchors.margins: -2
            radius: height / 2
            blur: 22
            color: Qt.rgba(0, 0, 0, 0.6)
        }

        UiText {
            id: name
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.height / 2 + 230 * root.factor
            text: Wallpapers.error || (root.current ? root.current.name : "")
            textFormat: Text.PlainText
            color: Theme.wallpaperText
            font.weight: Tokens.weightMedium
        }
    }
}
