import QtQuick
import qs.components
import qs.style

// One icon of the dock: grows as the pointer gets close, with its name above under the pointer
// and a mark below while the application is open.
Item {
    id: root

    property int size: 46
    property string name: ""
    property string icon: ""
    property bool grid: false // nine dots instead of an icon
    property bool running: false
    property real pointer: -1000 // on the parent's x

    readonly property real growth: 1 + 0.34 * Math.exp(-Math.pow((root.pointer - root.x - root.size / 2) / 62, 2))

    signal clicked()

    width: root.size
    height: root.size

    Item {
        id: tile
        anchors.fill: parent
        transformOrigin: Item.Bottom
        scale: root.growth

        Behavior on scale { FadeAnimation {} }

        AppIcon {
            anchors.fill: parent
            visible: !root.grid
            icon: root.icon
        }

        Rectangle {
            anchors.fill: parent
            visible: root.grid
            radius: 13
            color: Theme.cardHover

            Grid {
                anchors.centerIn: parent
                columns: 3
                spacing: 4

                Repeater {
                    model: 9

                    Rectangle {
                        width: 9
                        height: 9
                        radius: 3
                        color: Theme.text
                    }
                }
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height + 3
            width: 10
            height: 4
            radius: 2
            color: Theme.text
            visible: root.running
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.size - (root.size + 12) * tile.scale - height
        width: Math.ceil(label.implicitWidth) + 24
        height: 27
        radius: Tokens.radiusField
        color: Theme.background
        opacity: mouse.containsMouse ? 1 : 0

        Behavior on opacity { FadeAnimation {} }

        UiText {
            id: label
            anchors.centerIn: parent
            text: root.name
            textFormat: Text.PlainText
            font.pixelSize: Tokens.fontBody
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
