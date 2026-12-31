import QtQuick
import qs.style

// The top of a panel page: an optional way back, the title with a line under it, and buttons.
Item {
    id: root

    property string title: ""
    property string subtitle: ""
    property bool showBack: false

    default property alias trailing: trailingRow.data

    signal backClicked()

    width: parent ? parent.width : 0
    height: 34

    RoundButton {
        id: backButton
        anchors.verticalCenter: parent.verticalCenter
        visible: root.showBack
        filled: true
        glyph: Icons.chevronLeft
        onClicked: root.backClicked()
    }

    Column {
        anchors.left: root.showBack ? backButton.right : parent.left
        anchors.leftMargin: root.showBack ? 10 : 0
        anchors.right: trailingRow.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter

        UiText {
            width: parent.width
            text: root.title
            font.pixelSize: root.subtitle.length > 0 ? Tokens.fontDefault : Tokens.fontTitle
            font.weight: Tokens.weightMedium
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
