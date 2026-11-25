import QtQuick
import qs.components
import qs.style

Item {
    id: root

    property string glyph: ""
    property bool ready: false
    property bool muted: false
    property real level: 0
    // false: the left button is only the row's icon (brightness has nothing to mute)
    property bool toggleable: true
    property bool hasPage: true

    signal muteToggled()
    signal levelMoved(real level)
    signal pageRequested()

    width: parent ? parent.width : 0
    height: 28

    SoftButton {
        id: muteButton
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        implicitHeight: 28
        variant: root.muted ? "danger" : "ghost"
        glyph: root.glyph
        fontSize: Tokens.fontSmall
        enabled: root.ready && root.toggleable
        opacity: root.ready ? 1 : Tokens.disabledOpacity
        onClicked: root.muteToggled()
    }

    SoftSlider {
        anchors.left: muteButton.right
        anchors.leftMargin: 8
        anchors.right: percentLabel.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        from: 0
        to: 1
        stepSize: 0.01
        enabled: root.ready
        value: root.level
        onMoved: root.levelMoved(value)
    }

    UiText {
        id: percentLabel
        anchors.right: root.hasPage ? pageButton.left : parent.right
        anchors.rightMargin: root.hasPage ? 4 : 0
        anchors.verticalCenter: parent.verticalCenter
        width: 34
        horizontalAlignment: Text.AlignRight
        text: root.ready ? Math.round(root.level * 100) + "%" : "--"
        color: root.muted ? Theme.mutedText : Theme.text
        font.pixelSize: Tokens.fontBody
    }

    SoftButton {
        id: pageButton
        visible: root.hasPage
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        implicitHeight: 28
        variant: "ghost"
        glyph: Icons.chevronRight
        fontSize: Tokens.fontSmall
        onClicked: root.pageRequested()
    }
}
