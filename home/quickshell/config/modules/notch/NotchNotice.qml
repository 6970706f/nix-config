import QtQuick
import qs.components
import qs.style

// A notice on either side of the time, or a level as a bar (core/Notch).
NotchLayer {
    id: root

    property var notice: null

    readonly property bool isLevel: root.notice !== null && root.notice.level >= 0

    Rectangle {
        id: badge
        x: 8
        anchors.verticalCenter: parent.verticalCenter
        width: 24
        height: 22
        radius: Tokens.radiusSmall
        color: Theme.control

        Icon {
            anchors.centerIn: parent
            text: root.notice ? root.notice.icon : ""
            font.pixelSize: Tokens.iconSmall
        }
    }

    UiText {
        anchors.left: badge.right
        anchors.leftMargin: 10
        anchors.right: time.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.isLevel
        text: root.notice ? root.notice.label : ""
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    NotchTime {
        id: time
        anchors.centerIn: parent
        visible: !root.isLevel
    }

    MeterBar {
        anchors.left: badge.right
        anchors.leftMargin: 10
        anchors.right: detail.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        visible: root.isLevel
        value: root.isLevel ? root.notice.level : 0
    }

    UiText {
        id: detail
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        width: root.isLevel ? 48 : Math.round((parent.width - time.width) / 2) - 24
        horizontalAlignment: Text.AlignRight
        text: root.notice ? root.notice.detail : ""
        color: root.isLevel ? Theme.text : Theme.secondaryText
        font.weight: Tokens.weightMedium
        elide: Text.ElideRight
    }
}
