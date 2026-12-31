import QtQuick
import qs.style

// A pill button. Variants: "tonal" (the default), "accent" for the main action, "ghost" without
// a resting background. Nothing is ever red here: a dangerous action says so with its icon and
// text, so "danger" only exists as the accent fill.
Rectangle {
    id: root

    property string label: ""
    property string glyph: ""
    property string variant: "tonal"
    property int fontSize: Tokens.fontBody
    property color restColor: Theme.control

    readonly property bool hovered: mouse.containsMouse
    readonly property bool solid: root.variant === "accent" || root.variant === "danger"
    readonly property color contentColor: root.solid ? Theme.accentText : Theme.text

    signal clicked()

    implicitWidth: root.label.length > 0
        ? Math.ceil(content.implicitWidth) + Math.round(implicitHeight * 0.94)
        : implicitHeight
    implicitHeight: 34
    width: implicitWidth
    height: implicitHeight
    radius: height / 2
    opacity: root.enabled ? 1 : Tokens.disabledOpacity
    scale: mouse.pressed ? Tokens.pressedScale : 1
    border.width: root.activeFocus ? 2 : 0
    border.color: root.solid ? Theme.secondaryText : Theme.accent

    color: {
        if (root.solid)
            return root.hovered ? Theme.accentHover(Theme.accent) : Theme.accent;
        if (root.variant === "ghost")
            return root.hovered ? Theme.cardHover : "transparent";
        return root.hovered ? Qt.tint(root.restColor, Theme.tint(Theme.foreground, 0.08)) : root.restColor;
    }

    Behavior on color { ColorFade {} }
    Behavior on scale { FadeAnimation {} }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 6

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.glyph.length > 0
            text: root.glyph
            color: root.contentColor
            font.pixelSize: root.fontSize + 3
        }

        UiText {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.label.length > 0
            text: root.label
            color: root.contentColor
            font.pixelSize: root.fontSize
            font.weight: Tokens.weightMedium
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
