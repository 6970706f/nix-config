import QtQuick
import qs.components
import qs.style

// A tile of the control center: a click does the main thing, the arrow opens its options.
Rectangle {
    id: root

    property string glyph: ""
    property string title: ""
    property string detail: ""
    property bool checked: false
    property string optionsGlyph: "" // empty without options

    readonly property color contentColor: root.checked ? Theme.accentText : Theme.text
    readonly property bool hovered: mainMouse.containsMouse || optionsMouse.containsMouse

    signal clicked()
    signal optionsClicked()

    height: 64
    radius: Tokens.radiusTile
    scale: mainMouse.pressed ? 0.98 : 1
    color: {
        if (root.checked)
            return root.hovered ? Theme.accentHover(Theme.accent) : Theme.accent;
        return root.hovered ? Theme.cardHover : Theme.card;
    }

    Behavior on color { ColorFade {} }
    Behavior on scale { FadeAnimation {} }

    Icon {
        id: icon
        x: 13
        anchors.verticalCenter: parent.verticalCenter
        text: root.glyph
        color: root.contentColor
    }

    Column {
        anchors.left: icon.right
        anchors.leftMargin: 10
        anchors.right: parent.right
        anchors.rightMargin: root.optionsGlyph.length > 0 ? 29 : 10
        anchors.verticalCenter: parent.verticalCenter

        UiText {
            width: parent.width
            text: root.title
            color: root.contentColor
            font.weight: Tokens.weightMedium
            elide: Text.ElideRight
        }

        UiText {
            width: parent.width
            text: root.detail
            textFormat: Text.PlainText
            color: root.checked ? Theme.accentSecondaryText : Theme.secondaryText
            font.pixelSize: Tokens.fontSmall
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: mainMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    MouseArea {
        id: optionsMouse
        anchors.right: parent.right
        width: 29
        height: parent.height
        visible: root.optionsGlyph.length > 0
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.optionsClicked()

        Icon {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: -3
            text: root.optionsGlyph
            color: root.contentColor
        }
    }
}
