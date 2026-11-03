import QtQuick
import qs.components
import qs.services

Rectangle {
    id: root

    property string glyph: ""
    property string title: ""
    property string detail: ""
    property bool active: false
    property bool toggleable: true
    property bool hasPage: true
    property color accent: Theme.iris

    readonly property bool hovered: mainMouse.containsMouse || pageMouse.containsMouse

    signal toggled()
    signal pageRequested()

    height: 58
    color: {
        if (root.active)
            return Theme.tint(root.accent, root.hovered ? 0.22 : 0.14);
        return root.hovered ? Theme.raised : Theme.surface;
    }

    Rectangle {
        id: badge
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 30
        height: 30
        color: root.active ? root.accent : Theme.hover

        Icon {
            anchors.centerIn: parent
            text: root.glyph
            color: root.active ? Theme.onAccent : Theme.subtle
            font.pixelSize: 15
        }
    }

    Column {
        anchors.left: badge.right
        anchors.leftMargin: 8
        anchors.right: root.hasPage ? pageButton.left : parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        spacing: 1

        UiText {
            width: parent.width
            text: root.title
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        UiText {
            width: parent.width
            text: root.detail
            color: root.active ? root.accent : Theme.subtle
            font.pixelSize: 10
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: mainMouse
        anchors.left: parent.left
        anchors.right: root.hasPage ? pageButton.left : parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        hoverEnabled: true
        cursorShape: root.toggleable || root.hasPage ? Qt.PointingHandCursor : Qt.ArrowCursor
        acceptedButtons: Qt.LeftButton
        onClicked: {
            if (root.toggleable)
                root.toggled();
            else if (root.hasPage)
                root.pageRequested();
        }
    }

    Item {
        id: pageButton
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        visible: root.hasPage
        width: 24

        Rectangle {
            width: 1
            height: parent.height
            color: Theme.stroke
        }

        Icon {
            anchors.centerIn: parent
            text: Theme.icons.chevronRight
            color: pageMouse.containsMouse ? Theme.text : Theme.subtle
            font.pixelSize: 13
        }

        MouseArea {
            id: pageMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton
            onClicked: root.pageRequested()
        }
    }
}
