import QtQuick
import qs.style

// A choice among a few options, side by side: [{ key, label, glyph }]. `stretched` shares the
// width equally among them on a filled pill, as a tab bar does.
Rectangle {
    id: root

    property var options: []
    property var current: undefined
    property bool stretched: false
    property bool allRaised: false // every option looks pressable; none is the current one

    readonly property int inset: root.stretched ? 4 : 0
    readonly property real cellWidth: root.options.length > 0
        ? (root.width - root.inset * 2 - row.spacing * (root.options.length - 1)) / root.options.length
        : 0

    signal picked(var key)

    implicitWidth: row.implicitWidth + root.inset * 2
    implicitHeight: 30 + root.inset * 2
    height: implicitHeight
    radius: height / 2
    color: root.stretched ? Theme.card : "transparent"

    Row {
        id: row
        x: root.inset
        y: root.inset
        spacing: 4

        Repeater {
            model: root.options

            delegate: Rectangle {
                id: option

                required property var modelData
                readonly property bool isCurrent: root.current === option.modelData.key
                readonly property bool raised: option.isCurrent || root.allRaised

                width: root.stretched ? root.cellWidth : Math.ceil(optionContent.implicitWidth) + 26
                height: 30
                radius: 15
                color: option.raised
                    ? Theme.control
                    : (root.stretched && optionMouse.containsMouse ? Theme.cardHover : "transparent")

                Behavior on color { ColorFade {} }

                Row {
                    id: optionContent
                    anchors.centerIn: parent
                    spacing: 6

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: text.length > 0
                        text: option.modelData.glyph || ""
                        color: optionLabel.color
                    }

                    UiText {
                        id: optionLabel
                        anchors.verticalCenter: parent.verticalCenter
                        visible: text.length > 0
                        text: option.modelData.label || ""
                        color: option.raised || optionMouse.containsMouse ? Theme.text : Theme.secondaryText
                        font.pixelSize: Tokens.fontBody
                        font.weight: Tokens.weightMedium
                    }
                }

                MouseArea {
                    id: optionMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(option.modelData.key)
                }
            }
        }
    }
}
