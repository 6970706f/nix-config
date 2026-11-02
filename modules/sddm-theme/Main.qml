import QtQuick

Rectangle {
    id: root

    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    property bool failed: false
    property bool checking: false
    property bool faded: false
    property date now: new Date()

    function submit() {
        if (password.text.length === 0 || root.checking)
            return;
        root.failed = false;
        root.checking = true;
        sddm.login(config.user, password.text, sessionModel.lastIndex);
    }

    color: "black"

    Component.onCompleted: password.forceActiveFocus()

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
        font.pointSize: 110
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
        font.pointSize: 14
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
            }
            Keys.onEscapePressed: clear()
        }

        Row {
            anchors.centerIn: parent
            spacing: 5

            Repeater {
                model: password.text.length

                Rectangle {
                    width: 10
                    height: 10
                    radius: 5
                    color: "white"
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
            font.pointSize: 14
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
        font.pointSize: 11
        font.hintingPreference: Font.PreferNoHinting
        renderType: Text.CurveRendering
    }
}
