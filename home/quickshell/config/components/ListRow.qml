import QtQuick
import qs.style

// A row of a list: glyph, title with an optional second line, and anything on the right.
// `selected` paints it with the accent; `clickable: false` leaves only the look.
Rectangle {
    id: root

    property string glyph: ""
    property bool glyphFilled: false
    property bool glyphSpinning: false
    property string title: ""
    property string subtitle: ""
    property bool selected: false
    property bool clickable: true
    property bool highlight: true // a background under the pointer

    readonly property bool hovered: hover.hovered
    readonly property color contentColor: root.selected ? Theme.accentText : Theme.text

    // sits between the title and the right edge
    default property alias trailing: trailingRow.data

    signal clicked()

    width: parent ? parent.width : 0
    implicitHeight: Math.max(Tokens.rowHeight, labels.implicitHeight + 16)
    height: implicitHeight
    radius: Tokens.radiusRow
    color: {
        if (root.selected)
            return Theme.accent;
        return root.highlight && root.hovered ? Theme.cardHover : "transparent";
    }

    Behavior on color { ColorFade {} }

    HoverHandler {
        id: hover
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.clickable
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton
        onClicked: root.clicked()
    }

    Icon {
        id: icon
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        width: visible ? Tokens.iconSize : 0
        visible: root.glyph.length > 0
        text: root.glyph
        filled: root.glyphFilled
        color: root.contentColor

        RotationAnimator on rotation {
            running: root.glyphSpinning && root.visible
            loops: Animation.Infinite
            from: 0
            to: 360
            duration: 1000
            onRunningChanged: if (!running) icon.rotation = 0
        }
    }

    Column {
        id: labels
        anchors.left: icon.right
        anchors.leftMargin: icon.visible ? 12 : 0
        anchors.right: trailingRow.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter

        UiText {
            width: parent.width
            text: root.title
            textFormat: Text.PlainText
            color: root.contentColor
            font.weight: Tokens.weightMedium
            elide: Text.ElideRight
        }

        UiText {
            width: parent.width
            visible: text.length > 0
            text: root.subtitle
            textFormat: Text.PlainText
            color: root.selected ? Theme.accentSecondaryText : Theme.secondaryText
            font.pixelSize: Tokens.fontSmall
            elide: Text.ElideRight
        }
    }

    Row {
        id: trailingRow
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10
    }
}
