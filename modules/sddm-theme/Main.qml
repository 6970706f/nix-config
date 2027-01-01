import QtQuick

// the look of hyprlock's configuration (home/hyprland/hyprlock.nix), which quickshell's lock
// screen also had until it took the shell's own. Colors and font come from theme.conf, written
// by modules/desktop.nix.
Rectangle {
    id: root

    readonly property color background: config.background
    readonly property color foreground: config.foreground
    readonly property string fontFamily: config.font

    // style/Tokens.qml
    readonly property int fontSmall: 11
    readonly property int fontMedium: 14
    readonly property int durationFade: 200
    readonly property int durationSlide: 90
    readonly property int durationPop: 120
    readonly property real disabledOpacity: 0.45

    readonly property int clockSize: 110
    readonly property int markSize: 5
    readonly property int markSpacing: 5

    property bool authenticating: false
    property bool failed: false
    // what PAM reports besides the prompt, e.g. pam_faillock's lockout
    property string pamMessage: ""
    property date now: new Date()

    // the field fades out once it has been empty for a moment, and comes back on typing
    readonly property bool fieldAwake: password.text.length > 0 || root.failed
        || root.authenticating || fadeTimer.running

    function tint(c, alpha) {
        return Qt.rgba(c.r, c.g, c.b, alpha);
    }

    // one entry per typed character, so only the newest mark animates in
    function syncMarks() {
        const length = password.text.length;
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

    function submit() {
        if (root.authenticating || password.text.length === 0)
            return;
        root.failed = false;
        root.pamMessage = "";
        root.authenticating = true;
        sddm.login(config.user, password.text, sessionModel.lastIndex);
    }

    color: root.background

    Component.onCompleted: password.forceActiveFocus()

    ListModel {
        id: marks
    }

    Connections {
        target: sddm

        function onLoginFailed() {
            root.authenticating = false;
            root.failed = true;
            password.clear();
        }

        function onInformationMessage(message) {
            root.pamMessage = message;
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: root.now = new Date()
    }

    Timer {
        id: fadeTimer

        interval: 1500
        running: true
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.BlankCursor
        onClicked: password.forceActiveFocus()
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -160
        text: Qt.formatDateTime(root.now, "HH:mm")
        color: root.foreground
        font.family: root.fontFamily
        font.weight: Font.ExtraLight
        font.pixelSize: root.clockSize
        verticalAlignment: Text.AlignVCenter
        renderType: Text.NativeRendering
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -70
        text: root.now.toLocaleDateString(Qt.locale("en_US"), "dddd, dd MMMM").toLowerCase()
        color: root.tint(root.foreground, 0.45)
        font.family: root.fontFamily
        font.weight: Font.ExtraLight
        font.pixelSize: root.fontMedium
        verticalAlignment: Text.AlignVCenter
        renderType: Text.NativeRendering
    }

    Rectangle {
        id: field

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 60
        width: 240
        height: 44
        color: root.background
        border.width: 1
        border.color: root.tint(root.foreground, 0.35)
        opacity: root.fieldAwake ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: root.durationFade
            }
        }

        // only takes the keys; what was typed is drawn as marks below
        TextInput {
            id: password

            anchors.fill: parent
            opacity: 0
            focus: true
            echoMode: TextInput.Password
            readOnly: root.authenticating
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText

            onTextChanged: {
                if (text.length > 0) {
                    root.failed = false;
                    root.pamMessage = "";
                }
                fadeTimer.restart();
                root.syncMarks();
            }

            onAccepted: root.submit()

            Keys.onEscapePressed: clear()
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
            opacity: root.authenticating ? root.disabledOpacity : 1

            readonly property real contentWidth: markRow.implicitWidth + (marks.count > 0 ? root.markSpacing + caret.width : 0)
            readonly property bool overflowing: contentWidth > width

            Row {
                id: markRow

                anchors.verticalCenter: parent.verticalCenter
                x: track.overflowing ? track.width - track.contentWidth : (track.width - track.contentWidth) / 2
                spacing: root.markSpacing

                Behavior on x {
                    NumberAnimation {
                        duration: root.durationSlide
                        easing.type: Easing.OutCubic
                    }
                }

                Repeater {
                    model: marks

                    Rectangle {
                        width: root.markSize
                        height: root.markSize
                        color: root.foreground

                        // each new character drops into place
                        NumberAnimation on opacity {
                            from: 0
                            to: 1
                            duration: root.durationPop
                        }

                        NumberAnimation on scale {
                            from: 1.8
                            to: 1
                            duration: root.durationPop
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }

            Rectangle {
                id: caret

                anchors.verticalCenter: parent.verticalCenter
                x: markRow.x + markRow.implicitWidth + root.markSpacing
                width: 1
                height: 16
                color: root.foreground
                visible: marks.count > 0 && !root.authenticating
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
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: caret.height
                visible: track.overflowing

                gradient: Gradient {
                    orientation: Gradient.Horizontal

                    GradientStop {
                        position: 0
                        color: root.background
                    }

                    GradientStop {
                        position: 1
                        color: root.tint(root.background, 0)
                    }
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: password.text.length === 0
            text: root.failed ? "✕" : "···"
            color: root.failed ? root.foreground : root.tint(root.foreground, 0.33)
            font.family: root.fontFamily
            font.weight: Font.ExtraLight
            font.pixelSize: root.fontMedium
            verticalAlignment: Text.AlignVCenter
            renderType: Text.NativeRendering
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 120
        width: Math.min(implicitWidth, root.width - 32)
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: root.pamMessage.length > 0 ? root.pamMessage : config.user
        color: root.tint(root.foreground, root.pamMessage.length > 0 ? 0.7 : 0.3)
        font.family: root.fontFamily
        font.weight: Font.ExtraLight
        font.pixelSize: root.fontSmall
        verticalAlignment: Text.AlignVCenter
        renderType: Text.NativeRendering
    }
}
