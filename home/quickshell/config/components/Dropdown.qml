import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import qs.style

// A choice among many options: the current one and, after a click, the list to pick from.
// options: [{ key, label, details }].
Rectangle {
    id: root

    property var options: []
    property var current: undefined
    readonly property var currentOption: root.options.find(function(option) { return option.key === root.current; }) || null
    readonly property int rowHeight: 36
    readonly property int padding: 6

    signal picked(var key)

    implicitWidth: Math.ceil(content.implicitWidth) + 22
    implicitHeight: 36
    width: implicitWidth
    height: implicitHeight
    radius: Tokens.radiusField
    color: mouse.containsMouse || menu.opened ? Theme.cardHover : "transparent"
    border.width: root.activeFocus ? 2 : 0
    border.color: Theme.accent

    Behavior on color { ColorFade {} }

    Row {
        id: content
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.currentOption ? root.currentOption.label : ""
            color: Theme.secondaryText
        }

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            text: Icons.chevronDown
            color: Theme.secondaryText
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        // a press outside closes the menu, and this is outside of it
        property bool wasOpen: false
        onPressed: wasOpen = menu.visible
        onClicked: if (!wasOpen) menu.open()
    }

    activeFocusOnTab: true
    Keys.onReturnPressed: menu.open()
    Keys.onSpacePressed: menu.open()

    Popup {
        id: menu

        x: root.width - width
        y: root.height + 4
        width: 230
        height: Math.min(root.options.length, 9) * root.rowHeight + root.padding * 2
        padding: root.padding
        margins: 10 // from the edges of the window
        focus: true

        enter: Transition { FadeAnimation { property: "opacity"; from: 0; to: 1 } }
        exit: Transition { FadeAnimation { property: "opacity"; from: 1; to: 0 } }

        background: Rectangle {
            radius: 16
            color: Theme.background
            border.width: Tokens.borderWidth
            border.color: Theme.line

            RectangularShadow {
                anchors.fill: parent
                z: -1
                radius: parent.radius
                blur: 40
                offset.y: 12
                color: Theme.shadow
            }
        }

        contentItem: ListView {
            id: list
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.options
            focus: true
            highlightMoveDuration: 0
            onVisibleChanged: if (visible) currentIndex = Math.max(0, root.options.indexOf(root.currentOption))

            Keys.onReturnPressed: list.pick(list.currentIndex)
            Keys.onSpacePressed: list.pick(list.currentIndex)

            function pick(index) {
                const option = root.options[index];
                menu.close();
                if (option && option.key !== root.current)
                    root.picked(option.key);
            }

            delegate: Rectangle {
                id: row

                required property var modelData
                required property int index

                width: list.width
                height: root.rowHeight
                radius: 11
                color: {
                    if (row.modelData.key === root.current)
                        return Theme.control;
                    return rowMouse.containsMouse || (list.activeFocus && row.ListView.isCurrentItem) ? Theme.cardHover : "transparent";
                }

                UiText {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.label
                }

                UiText {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.details || ""
                    color: Theme.secondaryText
                    font.pixelSize: Tokens.fontSmall
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: list.pick(row.index)
                }
            }
        }
    }
}
