import Quickshell.Widgets
import QtQuick
import qs.components
import qs.services
import qs.style

// A notification as text: application, title and body. Nothing in it opens anything; the X is
// its only button, and what a click elsewhere does is up to the surface it's on.
Item {
    id: root

    required property var entry
    property int bodyLines: 3
    property bool showTime: true // in a list; on screen it's always "now"

    readonly property bool hovered: hover.hovered

    signal closeRequested()

    width: parent ? parent.width : 0
    implicitHeight: Math.max(picture.height, labels.implicitHeight)
    height: implicitHeight

    HoverHandler {
        id: hover
    }

    Item {
        id: picture
        width: 32
        height: 32

        AppIcon {
            anchors.fill: parent
            visible: !photo.visible
            icon: root.entry?.iconName ?? ""
            glyph: Icons.bell
        }

        // photos and avatars keep their colors
        ClippingRectangle {
            id: photo
            anchors.fill: parent
            visible: root.entry?.hasPicture === true && image.status === Image.Ready
            radius: Tokens.radiusIcon
            color: "transparent"

            Image {
                id: image
                anchors.fill: parent
                source: root.entry?.pictureSource ?? ""
                sourceSize.width: width * 2
                sourceSize.height: height * 2
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
    }

    Column {
        id: labels
        anchors.left: picture.right
        anchors.leftMargin: 12
        anchors.right: trailing.left
        anchors.rightMargin: 12
        spacing: 1

        UiText {
            width: parent.width
            text: root.entry?.title ?? ""
            textFormat: Text.PlainText
            font.weight: Tokens.weightMedium
            maximumLineCount: 1
            elide: Text.ElideRight
        }

        UiText {
            width: parent.width
            visible: text.length > 0
            text: root.entry?.displayBody ?? ""
            textFormat: Text.StyledText
            color: Theme.secondaryText
            linkColor: Theme.secondaryText
            font.pixelSize: Tokens.fontBody
            lineHeight: 1.1
            wrapMode: Text.Wrap
            maximumLineCount: root.bodyLines
            elide: Text.ElideRight
        }
    }

    Row {
        id: trailing
        anchors.right: parent.right
        anchors.rightMargin: -4
        spacing: 2

        // black and white have no color for urgency
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.entry?.critical === true
            text: Icons.error
            filled: true
            font.pixelSize: Tokens.iconSmall
        }

        UiText {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 150)
            rightPadding: 2
            text: {
                if (!root.entry)
                    return "";
                return root.showTime
                    ? root.entry.appLabel + " · " + NotificationService.timeLabel(root.entry.time)
                    : root.entry.appLabel;
            }
            textFormat: Text.PlainText
            color: Theme.secondaryText
            font.pixelSize: Tokens.fontSmall
            maximumLineCount: 1
            elide: Text.ElideRight
        }

        RoundButton {
            implicitWidth: 26
            glyph: Icons.close
            glyphSize: Tokens.iconSmall
            onClicked: root.closeRequested()
        }
    }
}
