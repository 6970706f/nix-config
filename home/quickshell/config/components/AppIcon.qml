import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import qs.style

// An application's icon from the system theme, without its colors: the shell is black and white.
// Without an icon to show, a glyph on an accent tile takes its place.
Item {
    id: root

    // an icon name, or anything an Image can load
    property string icon: ""
    property string glyph: Icons.apps
    property bool selected: false // on an accent row, where the tile has to stand out

    readonly property string source: {
        if (root.icon.length === 0)
            return "";
        if (root.icon.startsWith("/"))
            return "file://" + root.icon;
        return root.icon.indexOf("://") >= 0 ? root.icon : Quickshell.iconPath(root.icon, true);
    }

    implicitWidth: 32
    implicitHeight: 32

    IconImage {
        id: image

        anchors.fill: parent
        visible: root.source.length > 0
        // asking before there is a size would draw the icon twice, and an SVG at no size at all
        source: width > 0 ? root.source : ""
        asynchronous: true
        mipmap: true

        layer.enabled: visible
        layer.effect: MultiEffect {
            saturation: -1
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: !image.visible
        radius: Math.round(root.width * Tokens.radiusIcon / 32)
        color: root.selected ? Theme.accentText : Theme.accent

        Icon {
            anchors.centerIn: parent
            text: root.glyph
            filled: true
            color: root.selected ? Theme.accent : Theme.accentText
            font.pixelSize: Math.round(root.width * 0.62)
        }
    }
}
