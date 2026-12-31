import QtQuick
import qs.components
import qs.style

// One option of a page: glyph, name and description, and its control on the right.
Rectangle {
    id: root

    property string glyph: ""
    property string title: ""
    property string subtitle: ""
    property string caption: "" // a last line, dimmer
    property string error: ""

    default property alias control: controls.data

    width: parent ? parent.width : 0
    implicitHeight: Math.max(62, labels.implicitHeight + 22, controls.implicitHeight + 22)
    height: implicitHeight
    radius: Tokens.radiusCard
    color: Theme.card

    Icon {
        id: icon
        x: 18
        anchors.verticalCenter: parent.verticalCenter
        width: visible ? Tokens.iconSize : 0
        visible: root.glyph.length > 0
        text: root.glyph
    }

    Column {
        id: labels
        anchors.left: icon.right
        anchors.leftMargin: icon.visible ? 15 : 0
        anchors.right: controls.left
        anchors.rightMargin: 15
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        UiText {
            width: parent.width
            text: root.title
            font.weight: Tokens.weightMedium
            elide: Text.ElideRight
        }

        UiText {
            width: parent.width
            visible: text.length > 0
            text: root.subtitle
            textFormat: Text.PlainText
            color: Theme.secondaryText
            font.pixelSize: Tokens.fontSmall
            wrapMode: Text.Wrap
        }

        ErrorNote {
            text: root.error
        }

        UiText {
            width: parent.width
            visible: text.length > 0
            text: root.caption
            textFormat: Text.PlainText
            color: Theme.mutedText
            font.pixelSize: Tokens.fontCaption
            elide: Text.ElideRight
        }
    }

    Row {
        id: controls
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
    }
}
