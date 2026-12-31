import QtQuick
import qs.components
import qs.style

// A button on the wallpaper: a glyph or a word, white whatever the theme is.
Rectangle {
    id: root

    property string glyph: ""
    property bool glyphFilled: false
    property string label: ""
    property bool active: false // the panel it opens is open
    property int padding: root.glyph.length > 0 ? 7 : 10

    readonly property bool hovered: mouse.containsMouse

    signal clicked()
    signal middleClicked()
    signal scrolled(int steps)

    implicitWidth: Math.ceil(content.implicitWidth) + root.padding * 2
    implicitHeight: 30
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    radius: Tokens.radiusControl
    color: root.active || root.hovered ? Theme.wallpaperHover : "transparent"

    Behavior on color { ColorFade {} }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 4

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.glyph.length > 0
            text: root.glyph
            filled: root.glyphFilled
            color: Theme.wallpaperText
            font.pixelSize: Tokens.iconBar
        }

        UiText {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.label.length > 0
            text: root.label
            color: Theme.wallpaperText
            font.pixelSize: root.glyph.length > 0 ? Tokens.fontBody : Tokens.fontLarge
            font.features: ({ tnum: 1 })
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onClicked: function(event) {
            if (event.button === Qt.MiddleButton)
                root.middleClicked();
            else
                root.clicked();
        }
        onWheel: function(wheel) {
            root.scrolled(wheel.angleDelta.y > 0 ? 1 : -1);
        }
    }
}
