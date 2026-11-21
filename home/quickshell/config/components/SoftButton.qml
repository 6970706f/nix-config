import QtQuick
import qs.style

Rectangle {
    id: root

    property string label: ""
    property string glyph: ""
    property string variant: "tonal"
    property color accent: Theme.accent
    property int fontSize: Tokens.fontBody

    readonly property bool hovered: mouse.containsMouse
    readonly property color contentColor: {
        if (root.variant === "accent")
            return Theme.accentText;
        if (root.variant === "danger")
            return Theme.error;
        return Theme.text;
    }

    signal clicked()

    implicitWidth: Math.ceil(content.implicitWidth) + (root.label.length > 0 ? 24 : 0)
    implicitHeight: 32
    width: root.label.length > 0 ? implicitWidth : implicitHeight
    height: implicitHeight
    opacity: root.enabled ? 1 : Tokens.disabledOpacity
    border.width: root.variant === "tonal" || root.variant === "danger" ? 1 : 0
    border.color: root.variant === "danger" ? Theme.error : Theme.border

    color: {
        if (root.variant === "accent")
            return root.hovered ? Theme.accentHover(root.accent) : root.accent;
        return root.hovered ? Theme.hover : "transparent";
    }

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
}
