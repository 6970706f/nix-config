import QtQuick
import qs.style

// A level with its glyph button, slider and percentage: volume, microphone, brightness.
Item {
    id: root

    property string glyph: ""
    property bool ready: true
    property bool muted: false
    property real level: 0
    property bool toggleable: true // false: the glyph is only a label (brightness can't be muted)
    property bool plainGlyph: false // no resting background, for a row that is already on a card

    readonly property bool dragging: slider.pressed

    default property alias trailing: trailingRow.data

    signal muteToggled()
    signal levelMoved(real level)

    width: parent ? parent.width : 0
    implicitHeight: 32
    height: implicitHeight

    RoundButton {
        id: button
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: 32
        filled: !root.plainGlyph
        glyph: root.glyph
        enabled: root.ready && root.toggleable
        opacity: root.ready ? 1 : Tokens.disabledOpacity
        onClicked: root.muteToggled()
    }

    SoftSlider {
        id: slider
        anchors.left: button.right
        anchors.leftMargin: 12
        anchors.right: percent.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        enabled: root.ready
        opacity: root.muted || !root.ready ? 0.4 : 1
        onMoved: root.levelMoved(value)

        // dragging breaks a plain binding on value; this one comes back when the drag ends
        Binding on value {
            when: !slider.pressed
            value: root.level
        }
    }

    UiText {
        id: percent
        anchors.right: trailingRow.left
        anchors.rightMargin: trailingRow.width > 0 ? 8 : 0
        anchors.verticalCenter: parent.verticalCenter
        width: 38
        horizontalAlignment: Text.AlignRight
        text: root.ready ? Math.round(root.level * 100) + "%" : "--"
        font.pixelSize: Tokens.fontBody
        font.weight: Tokens.weightMedium
    }

    Row {
        id: trailingRow
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
    }
}
