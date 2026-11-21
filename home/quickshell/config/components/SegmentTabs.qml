import QtQuick
import qs.style

Item {
    id: root

    property var tabs: []
    property string current: ""
    property color accent: Theme.accent

    readonly property real tabWidth: root.tabs.length > 0 ? root.width / root.tabs.length : 0

    signal picked(string key)

    width: parent ? parent.width : 0
    height: 36

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Theme.border
    }

    Row {
        Repeater {
            model: root.tabs

            delegate: Item {
                id: tab
                required property var modelData
                readonly property bool isCurrent: root.current === tab.modelData.key
                width: root.tabWidth
                height: root.height

                Rectangle {
                    anchors.fill: parent
                    color: tabMouse.containsMouse && !tab.isCurrent ? Theme.hover : "transparent"
                }

                UiText {
                    anchors.centerIn: parent
                    text: tab.modelData.label
                    color: tab.isCurrent ? Theme.text : Theme.secondaryText
                    font.pixelSize: Tokens.fontBody
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    visible: tab.isCurrent
                    width: parent.width
                    height: Tokens.accentStrip
                    color: root.accent
                }

                MouseArea {
                    id: tabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(tab.modelData.key)
                }
            }
        }
    }
}
