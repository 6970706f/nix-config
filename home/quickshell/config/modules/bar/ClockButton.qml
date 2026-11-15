import Quickshell
import QtQuick
import qs.components
import qs.services

Item {
    id: root

    signal clicked()

    width: Math.ceil(clockContent.implicitWidth) + 20
    height: Theme.tabHeight

    SystemClock {
        id: systemClock
        precision: SystemClock.Minutes
    }

    Rectangle {
        anchors.fill: parent
        color: clockMouse.containsMouse ? Theme.hover : "transparent"
    }

    Row {
        id: clockContent
        anchors.centerIn: parent
        spacing: 9

        UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatDateTime(systemClock.date, "HH:mm")
            font.pixelSize: 12
        }

        UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: systemClock.date.toLocaleDateString(Qt.locale("en_US"), "ddd, d MMM")
            color: Theme.secondaryText
            font.pixelSize: 12
        }
    }

    MouseArea {
        id: clockMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton
        onClicked: root.clicked()
    }
}
