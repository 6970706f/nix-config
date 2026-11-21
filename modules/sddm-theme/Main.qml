import QtQuick

Rectangle {
    id: root

    readonly property string fontFamily: config.font
    property bool failed: false
    property bool checking: false
    property bool faded: false
    property date now: new Date()

    readonly property int markSize: 5
    readonly property int markSpacing: 5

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
        if (password.text.length === 0 || root.checking)
            return;
        root.failed = false;
        root.checking = true;
        sddm.login(config.user, password.text, sessionModel.lastIndex);
    }

    color: "black"

    Component.onCompleted: password.forceActiveFocus()

    ListModel {
        id: marks
    }

    Connections {
        target: sddm

        function onLoginFailed() {
            root.checking = false;
            root.failed = true;
            root.faded = false;
            failTimer.restart();
            password.clear();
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
        onTriggered: root.faded = password.text.length === 0 && !root.failed
    }

    Timer {
        id: failTimer

        interval: 2000
        onTriggered: {
            root.failed = false;
            fadeTimer.restart();
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.BlankCursor
        onPressed: password.forceActiveFocus()
    }

    Text {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -160
        text: Qt.formatTime(root.now, "HH:mm")
        color: "white"
        font.family: root.fontFamily
        font.weight: Font.ExtraLight
        font.pixelSize: 110
        font.hintingPreference: Font.PreferNoHinting
        renderType: Text.CurveRendering
    }

    Text {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -70
        text: root.now.toLocaleDateString(Qt.locale("en_US"), "dddd, dd MMMM").toLowerCase()
        color: Qt.rgba(1, 1, 1, 0.45)
        font.family: root.fontFamily
        font.weight: Font.ExtraLight
        font.pixelSize: 14
        font.hintingPreference: Font.PreferNoHinting
        renderType: Text.CurveRendering
    }

    Rectangle {
        id: field

        anchors.centerIn: parent
        anchors.verticalCenterOffset: 60
        width: 240
        height: 44
        clip: true
        color: "black"
        opacity: root.faded ? 0 : 1
        border.width: 1
        border.color: {
            if (root.checking || root.failed)
                return "white";
            return keyboard.capsLock ? Qt.rgba(1, 1, 1, 0.7) : Qt.rgba(1, 1, 1, 0.35);
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 200
            }
        }

        TextInput {
            id: password

            anchors.fill: parent
            echoMode: TextInput.Password
            color: "transparent"
            selectionColor: "transparent"
            selectedTextColor: "transparent"
            cursorDelegate: Item {}
            onAccepted: root.submit()
            onTextChanged: {
                if (text.length > 0)
                    root.failed = false;
                root.faded = false;
                fadeTimer.restart();
                root.syncMarks();
            }
            Keys.onEscapePressed: clear()
        }

        // same as quickshell's lock (home/quickshell/config/modules/lock/LockSurface.qml):
        // the marks stay centred while they fit, then slide left so the newest one and the
        // caret stay in view, and the oldest fade out under the left edge
        Item {
            id: track

            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            clip: true
            opacity: root.checking ? 0.45 : 1

            readonly property real contentWidth: markRow.implicitWidth + (marks.count > 0 ? root.markSpacing + caret.width : 0)
            readonly property bool overflowing: contentWidth > width

            Row {
                id: markRow

                anchors.verticalCenter: parent.verticalCenter
                x: track.overflowing ? track.width - track.contentWidth : (track.width - track.contentWidth) / 2
                spacing: root.markSpacing

                Behavior on x {
                    NumberAnimation {
                        duration: 90
                        easing.type: Easing.OutCubic
                    }
                }

                Repeater {
                    model: marks

                    Rectangle {
                        width: root.markSize
                        height: root.markSize
                        color: "white"

                        NumberAnimation on opacity {
                            from: 0
                            to: 1
                            duration: 120
                        }

                        NumberAnimation on scale {
                            from: 1.8
                            to: 1
                            duration: 120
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
                color: "white"
                visible: marks.count > 0 && !root.checking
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

                    GradientStop {
                        position: 0
                        color: "black"
                    }

                    GradientStop {
                        position: 1
                        color: Qt.rgba(0, 0, 0, 0)
                    }
                }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: password.text.length === 0
            text: root.failed ? "✕" : "···"
            color: root.failed ? "white" : Qt.rgba(1, 1, 1, 0.33)
            font.family: root.fontFamily
            font.weight: Font.ExtraLight
            font.pixelSize: 14
            font.hintingPreference: Font.PreferNoHinting
            renderType: Text.CurveRendering
        }
    }

    Text {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 120
        text: config.user
        color: Qt.rgba(1, 1, 1, 0.3)
        font.family: root.fontFamily
        font.weight: Font.ExtraLight
        font.pixelSize: 11
        font.hintingPreference: Font.PreferNoHinting
        renderType: Text.CurveRendering
    }
}
