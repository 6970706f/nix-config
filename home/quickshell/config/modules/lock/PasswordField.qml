import QtQuick
import QtQuick.Effects
import qs.components
import qs.style

// The launcher's field for a password: a pill with a mark for each character, and a round
// button that sends it. The password itself lives in LockScreen, shared by every screen.
Item {
    id: root

    required property var lockScreen
    property bool shown: false

    readonly property int fieldWidth: 272
    readonly property int markSize: 8
    readonly property int markSpacing: 6

    width: root.fieldWidth + 10 + root.height
    height: 56
    // not `visible`: a field that isn't visible loses the focus, and the first key has to count
    opacity: root.shown ? 1 : 0

    Behavior on opacity { FadeAnimation {} }

    function takeFocus() {
        input.forceActiveFocus();
    }

    // one entry per typed character, appended and removed one at a time so only the
    // newest mark animates in (an integer model would rebuild them all on every key)
    ListModel {
        id: marks
    }

    function syncMarks() {
        const length = root.lockScreen.password.length;
        if (length === 0)
            marks.clear();
        while (marks.count < length)
            marks.append({});
        while (marks.count > length)
            marks.remove(marks.count - 1);
        caret.opacity = 1;
        caretBlink.restart();
    }

    Connections {
        target: root.lockScreen

        function onPasswordChanged() {
            if (input.text !== root.lockScreen.password)
                input.text = root.lockScreen.password;
            root.syncMarks();
        }
    }

    component Shadow: RectangularShadow {
        radius: height / 2
        blur: 40
        offset.y: 12
        color: Theme.shadow
    }

    // both below both, or one's shadow would darken the other
    Shadow {
        anchors.fill: field
    }

    Shadow {
        anchors.fill: button
    }

    Rectangle {
        id: field
        width: root.fieldWidth
        height: parent.height
        radius: height / 2
        color: Theme.background
        // the edge, over a wallpaper of the same color
        border.width: Tokens.borderWidth
        border.color: Theme.line

        Icon {
            id: lockIcon
            x: 20
            anchors.verticalCenter: parent.verticalCenter
            text: Icons.lock
        }

        // only takes the keys; what was typed is drawn as marks below
        TextInput {
            id: input

            anchors.fill: parent
            opacity: 0
            focus: true
            echoMode: TextInput.Password
            readOnly: root.lockScreen.authenticating
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText

            onTextChanged: {
                if (text !== root.lockScreen.password)
                    root.lockScreen.password = text;
            }

            onAccepted: root.lockScreen.submit()

            Keys.onPressed: function(event) {
                root.lockScreen.keyPressed(event);
                event.accepted = event.key === Qt.Key_Escape;
                if (event.accepted)
                    root.lockScreen.password = "";
            }
        }

        // past the width they slide left so the newest one and the caret stay in view, and the
        // oldest fade out under the left edge
        Item {
            id: track

            anchors.left: lockIcon.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: 22
            height: parent.height
            clip: true
            // dimmed while PAM checks the password
            opacity: root.lockScreen.authenticating ? Tokens.disabledOpacity : 1

            readonly property real contentWidth: markRow.implicitWidth + (marks.count > 0 ? root.markSpacing : 0) + caret.width
            readonly property bool overflowing: contentWidth > width

            UiText {
                anchors.verticalCenter: parent.verticalCenter
                visible: marks.count === 0
                text: "Password"
                color: Theme.secondaryText
                font.pixelSize: Tokens.fontHeadline
            }

            Row {
                id: markRow

                anchors.verticalCenter: parent.verticalCenter
                x: Math.min(0, track.width - track.contentWidth)
                spacing: root.markSpacing

                Behavior on x { MoveAnimation {} }

                Repeater {
                    model: marks

                    Rectangle {
                        width: root.markSize
                        height: root.markSize
                        radius: root.markSize / 2
                        color: Theme.text

                        // each new character drops into place
                        NumberAnimation on opacity { from: 0; to: 1; duration: Tokens.durationFast }
                        NumberAnimation on scale { from: 1.8; to: 1; duration: Tokens.durationMove; easing.type: Easing.OutCubic }
                    }
                }
            }

            Rectangle {
                id: caret

                anchors.verticalCenter: parent.verticalCenter
                x: markRow.x + markRow.implicitWidth + (marks.count > 0 ? root.markSpacing : 0)
                width: 1
                height: 24
                color: Theme.text
                visible: root.shown && !root.lockScreen.authenticating
            }

            Timer {
                id: caretBlink
                interval: 530
                repeat: true
                running: caret.visible
                onTriggered: caret.opacity = caret.opacity > 0 ? 0 : 1
            }

            // only as tall as what it covers: at the full height it would paint over the field's edge
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: caret.height
                visible: track.overflowing

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Theme.background }
                    GradientStop { position: 1; color: Theme.tint(Theme.background, 0) }
                }
            }
        }
    }

    RoundButton {
        id: button
        anchors.right: parent.right
        implicitWidth: root.height
        visible: root.opacity > 0
        filled: true
        restColor: Theme.background
        border.width: Tokens.borderWidth
        border.color: Theme.line
        glyph: root.lockScreen.authenticating ? Icons.busy : Icons.submit
        glyphSize: Tokens.iconSize
        spinning: root.lockScreen.authenticating
        onClicked: {
            root.takeFocus();
            root.lockScreen.submit();
        }
    }

    Component.onCompleted: {
        // a second monitor plugged in halfway through
        root.syncMarks();
        input.text = root.lockScreen.password;
        root.takeFocus();
    }
}
