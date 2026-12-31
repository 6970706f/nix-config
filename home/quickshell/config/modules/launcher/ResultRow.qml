import QtQuick
import qs.components
import qs.style
import "FileIcons.js" as FileIcons

// One result: the title of its group when it starts one, an icon, the name with what was typed
// marked in it, and what it is or does on the right.
Item {
    id: root

    required property var modelData
    required property int index

    property string group: "" // the title above it; empty when it isn't the first of its group
    property bool selected: false
    property string details: ""
    property string match: "" // what to mark in the name, in lower case

    // a list that isn't shown keeps its rows for a while after the results are gone
    readonly property var item: root.modelData || ({})
    readonly property string name: String(root.item.name || root.item.id || "")
    readonly property int matchAt: root.match.length > 0 ? root.name.toLowerCase().indexOf(root.match) : -1
    readonly property color contentColor: root.selected ? Theme.accentText : Theme.text

    signal clicked()
    signal pointed()

    height: row.height + title.height

    UiText {
        id: title
        x: 13
        height: root.group.length > 0 ? 30 : 0
        visible: root.group.length > 0
        topPadding: 6
        verticalAlignment: Text.AlignVCenter
        text: root.group
        color: Theme.secondaryText
        font.pixelSize: Tokens.fontSmall
        font.weight: Tokens.weightMedium
    }

    Rectangle {
        id: row
        anchors.top: title.bottom
        width: parent.width
        height: Tokens.rowHeight
        radius: Tokens.radiusRow
        color: root.selected ? Theme.accent : "transparent"

        AppIcon {
            id: appIcon
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            height: 28
            visible: root.item.type === "app"
            icon: visible ? String(root.item.icon || "") : ""
            selected: root.selected
        }

        Icon {
            anchors.centerIn: appIcon
            visible: !appIcon.visible
            text: {
                const item = root.item;
                if (item.type === "directory")
                    return Icons.folder;
                if (item.type === "file")
                    return Icons[FileIcons.kind(item.name)];
                // the session's actions bring the glyph itself, the others its name
                return Icons[item.glyph] || item.glyph || "";
            }
            filled: root.item.type === "directory"
            color: root.contentColor
            font.pixelSize: 18
        }

        Row {
            id: label
            anchors.left: appIcon.right
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter

            readonly property real room: detailsLabel.x - x - 12

            UiText {
                id: before
                width: Math.min(implicitWidth, label.room)
                text: root.matchAt < 0 ? root.name : root.name.slice(0, root.matchAt)
                textFormat: Text.PlainText
                color: root.contentColor
                elide: Text.ElideRight
            }

            UiText {
                id: marked
                visible: root.matchAt >= 0
                width: Math.min(implicitWidth, Math.max(0, label.room - before.width))
                text: visible ? root.name.slice(root.matchAt, root.matchAt + root.match.length) : ""
                textFormat: Text.PlainText
                color: root.contentColor
                font.weight: Tokens.weightStrong
                font.underline: true
                elide: Text.ElideRight
            }

            UiText {
                visible: root.matchAt >= 0
                width: Math.min(implicitWidth, Math.max(0, label.room - before.width - marked.width))
                text: visible ? root.name.slice(root.matchAt + root.match.length) : ""
                textFormat: Text.PlainText
                color: root.contentColor
                elide: Text.ElideRight
            }
        }

        UiText {
            id: detailsLabel
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width * 0.52)
            text: root.details
            textFormat: Text.PlainText
            color: root.selected ? Theme.accentSecondaryText : Theme.secondaryText
            font.pixelSize: Tokens.fontSmall
            elide: Text.ElideMiddle
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.clicked()
            onPositionChanged: root.pointed()
        }
    }
}
