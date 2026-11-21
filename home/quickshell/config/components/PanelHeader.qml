import QtQuick
import qs.style

Item {
    id: root

    property string glyph: ""
    property color accent: Theme.accent
    property string title: ""
    property string subtitle: ""
    property bool showBack: false

    default property alias trailing: trailingRow.data

    signal backClicked()

    width: parent ? parent.width : 0
    height: 40

    SoftButton {
        id: backButton
        anchors.verticalCenter: parent.verticalCenter
        visible: root.showBack
        implicitHeight: 28
        variant: "ghost"
        glyph: Icons.chevronLeft
        fontSize: Tokens.fontDefault
        onClicked: root.backClicked()
    }

    Icon {
        id: badge
        anchors.left: root.showBack ? backButton.right : parent.left
        anchors.leftMargin: root.showBack ? 6 : 0
        anchors.verticalCenter: parent.verticalCenter
        width: 22
        text: root.glyph
        color: root.accent
        font.pixelSize: Tokens.fontTitle
    }

    Column {
        anchors.left: badge.right
        anchors.leftMargin: 10
        anchors.right: trailingRow.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        UiText {
            width: parent.width
            text: root.title
            font.pixelSize: Tokens.fontMedium
            elide: Text.ElideRight
        }

        UiText {
            width: parent.width
            visible: text.length > 0
            text: root.subtitle
            color: Theme.secondaryText
            font.pixelSize: Tokens.fontSmall
            elide: Text.ElideRight
        }
    }

    Row {
        id: trailingRow
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
    }
}
