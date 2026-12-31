import QtQuick
import qs.style

// A round button with a glyph and no label. `filled` gives it a resting background.
Rectangle {
    id: root

    property string glyph: ""
    property bool filled: false
    property bool filledGlyph: false
    property bool spinning: false
    property color restColor: Theme.card
    property color hoverColor: root.filled ? Theme.control : Theme.cardHover
    property alias glyphColor: icon.color
    property alias glyphSize: icon.font.pixelSize

    readonly property bool hovered: mouse.containsMouse

    signal clicked()

    implicitWidth: root.filled ? 32 : 30
    implicitHeight: implicitWidth
    radius: height / 2
    opacity: root.enabled ? 1 : Tokens.disabledOpacity
    scale: mouse.pressed ? 0.92 : 1
    color: {
        if (root.activeFocus || root.hovered)
            return root.hoverColor;
        return root.filled ? root.restColor : "transparent";
    }

    Behavior on color { ColorFade {} }
    Behavior on scale { FadeAnimation {} }

    Icon {
        id: icon
        anchors.centerIn: parent
        text: root.glyph
        filled: root.filledGlyph
        font.pixelSize: Tokens.iconBar

        RotationAnimator on rotation {
            running: root.spinning && root.visible
            loops: Animation.Infinite
            from: 0
            to: 360
            duration: 1000
            onRunningChanged: if (!running) icon.rotation = 0
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        acceptedButtons: Qt.LeftButton
        onClicked: root.clicked()
    }

    Keys.onReturnPressed: root.clicked()
    Keys.onEnterPressed: root.clicked()
    Keys.onSpacePressed: root.clicked()
}
