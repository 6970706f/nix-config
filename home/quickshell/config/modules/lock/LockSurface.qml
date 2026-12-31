import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.components
import qs.style

// one screen of the lock: the layout hyprlock had, with offsets from the centre
WlSessionLockSurface {
    id: surface

    required property var lockScreen

    readonly property int clockSize: 110
    readonly property int markSize: 5
    readonly property int markSpacing: 5
    // the field fades out once it has been empty for a moment, and comes back on typing
    readonly property bool fieldAwake: lockScreen.password.length > 0 || lockScreen.failed
        || lockScreen.authenticating || fadeTimer.running

    color: Theme.background

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Timer {
        id: fadeTimer
        interval: 1500
        running: true
    }

    Connections {
        target: surface.lockScreen

        function onPasswordChanged() {
            if (input.text !== surface.lockScreen.password)
                input.text = surface.lockScreen.password;
            fadeTimer.restart();
            surface.syncMarks();
        }
    }

    // one entry per typed character, appended and removed one at a time so only the
    // newest mark animates in (an integer model would rebuild them all on every key)
    ListModel {
        id: marks
    }

    function syncMarks() {
        const length = surface.lockScreen.password.length;
        if (length === 0) {
            marks.clear();
            return;
        }
        while (marks.count < length)
            marks.append({});
        while (marks.count > length)
            marks.remove(marks.count - 1);
        caret.opacity = 1;
        caretBlink.restart();
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.BlankCursor
        onClicked: input.forceActiveFocus()
    }

    UiText {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -160
        text: Qt.formatDateTime(clock.date, "HH:mm")
        color: Theme.foreground
        font.pixelSize: surface.clockSize
    }

    UiText {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -70
        text: clock.date.toLocaleDateString(Qt.locale("en_US"), "dddd, dd MMMM").toLowerCase()
        color: Theme.tint(Theme.foreground, 0.45)
        font.pixelSize: Tokens.fontDefault
    }

    Rectangle {
        id: field

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 60
        width: 240
        height: 44
        color: Theme.background
        border.width: Tokens.borderWidth
        border.color: Theme.tint(Theme.foreground, 0.35)
        opacity: surface.fieldAwake ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Tokens.durationFast }
        }

        // only takes the keys; what was typed is drawn as dots below
        TextInput {
            id: input

            anchors.fill: parent
            opacity: 0
            focus: true
            echoMode: TextInput.Password
            readOnly: surface.lockScreen.authenticating
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText

            onTextChanged: {
                if (text !== surface.lockScreen.password)
                    surface.lockScreen.password = text;
            }

            onAccepted: surface.lockScreen.submit()

            Keys.onEscapePressed: surface.lockScreen.password = ""
        }

        // the marks, centred while they fit; past that they slide left so the newest one and
        // the caret stay in view, and the oldest fade out under the left edge
        Item {
            id: track

            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            clip: true
            // dimmed while PAM checks the password
            opacity: surface.lockScreen.authenticating ? Tokens.disabledOpacity : 1

            readonly property real contentWidth: markRow.implicitWidth + (marks.count > 0 ? surface.markSpacing + caret.width : 0)
            readonly property bool overflowing: contentWidth > width

            Row {
                id: markRow

                anchors.verticalCenter: parent.verticalCenter
                x: track.overflowing ? track.width - track.contentWidth : (track.width - track.contentWidth) / 2
                spacing: surface.markSpacing

                Behavior on x {
                    NumberAnimation { duration: Tokens.durationMove; easing.type: Easing.OutCubic }
                }

                Repeater {
                    model: marks

                    Rectangle {
                        width: surface.markSize
                        height: surface.markSize
                        color: Theme.foreground

                        // each new character drops into place
                        NumberAnimation on opacity { from: 0; to: 1; duration: Tokens.durationFast }
                        NumberAnimation on scale { from: 1.8; to: 1; duration: Tokens.durationMove; easing.type: Easing.OutCubic }
                    }
                }
            }

            Rectangle {
                id: caret

                anchors.verticalCenter: parent.verticalCenter
                x: markRow.x + markRow.implicitWidth + surface.markSpacing
                width: 1
                height: 16
                color: Theme.foreground
                visible: marks.count > 0 && !surface.lockScreen.authenticating
            }

            Timer {
                id: caretBlink
                interval: 530
                repeat: true
                running: caret.visible
                onTriggered: caret.opacity = caret.opacity > 0 ? 0 : 1
            }

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 28
                visible: track.overflowing

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Theme.background }
                    GradientStop { position: 1; color: Theme.tint(Theme.background, 0) }
                }
            }
        }

        UiText {
            anchors.centerIn: parent
            visible: surface.lockScreen.password.length === 0
            text: surface.lockScreen.failed ? "✕" : "···"
            color: surface.lockScreen.failed ? Theme.foreground : Theme.tint(Theme.foreground, 0.33)
            font.pixelSize: Tokens.fontDefault
        }
    }

    UiText {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 120
        width: Math.min(implicitWidth, surface.width - 32)
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: surface.lockScreen.pamMessage.length > 0 ? surface.lockScreen.pamMessage : surface.lockScreen.user
        color: Theme.tint(Theme.foreground, surface.lockScreen.pamMessage.length > 0 ? 0.7 : 0.3)
        font.pixelSize: Tokens.fontSmall
    }

    Component.onCompleted: input.forceActiveFocus()
}
