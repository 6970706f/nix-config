import Quickshell.Wayland
import QtQuick
import qs.components
import qs.modules.dialogs
import qs.services
import qs.style

// One screen of the lock: the time over the blurred wallpaper and, once a key or the mouse is
// used, the password and the ways to pause or end the session.
WlSessionLockSurface {
    id: surface

    required property var lockScreen

    readonly property int clockSize: 128
    readonly property string screenName: surface.screen ? surface.screen.name : ""
    readonly property bool asking: surface.lockScreen.asking.length > 0 && surface.lockScreen.askingOn === surface.screenName
    // white over the wallpaper; without one, the text of the plain background
    readonly property color ink: backdrop.ready ? Theme.wallpaperText : Theme.text

    color: Theme.background

    property real progress: 0
    Behavior on progress { MoveAnimation {} }
    Component.onCompleted: surface.progress = 1

    // the question takes the place of the time and the field
    property real presence: surface.asking ? 0 : 1
    Behavior on presence { FadeAnimation {} }

    LockBackdrop {
        id: backdrop
        anchors.fill: parent
        screenName: surface.screenName
    }

    MouseArea {
        property point last: Qt.point(-1, -1)

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: surface.lockScreen.active ? Qt.ArrowCursor : Qt.BlankCursor
        onClicked: {
            surface.lockScreen.wake();
            password.takeFocus();
        }
        // the lock coming up under a pointer that holds still isn't a movement
        onPositionChanged: function(mouse) {
            if (last.x >= 0 && (mouse.x !== last.x || mouse.y !== last.y))
                surface.lockScreen.wake();
            last = Qt.point(mouse.x, mouse.y);
        }
    }

    LockStatus {
        anchors.right: parent.right
        anchors.rightMargin: 18
        ink: surface.ink
        opacity: surface.progress
        layer.enabled: backdrop.ready
    }

    Item {
        anchors.fill: parent
        anchors.topMargin: 10 * (1 - surface.progress)
        opacity: surface.progress * surface.presence

        UiText {
            id: time
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -150
            text: Clock.time
            color: surface.ink
            font.pixelSize: surface.clockSize
            font.weight: Tokens.weightStrong
            font.features: ({ tnum: 1 })
        }

        UiText {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -62
            text: Clock.format(Clock.date, "dddd, d MMMM")
            color: surface.ink
            font.pixelSize: Tokens.fontHeadline
            font.weight: Tokens.weightMedium
        }

        PasswordField {
            id: password
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 48
            lockScreen: surface.lockScreen
            shown: surface.lockScreen.active
        }

        // what went wrong, or is about to
        Row {
            id: note

            readonly property bool capsLock: surface.lockScreen.capsLock && !surface.lockScreen.failed

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: password.bottom
            anchors.topMargin: 18
            spacing: 7
            opacity: surface.lockScreen.active && noteText.text.length > 0 ? 1 : 0

            Behavior on opacity { FadeAnimation {} }

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                text: note.capsLock ? Icons.capsLock : Icons.error
                color: surface.ink
                font.pixelSize: Tokens.iconSmall
            }

            UiText {
                id: noteText
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, surface.width - 80)
                text: {
                    if (surface.lockScreen.pamMessage.length > 0)
                        return surface.lockScreen.pamMessage;
                    if (surface.lockScreen.failed)
                        return "Wrong password";
                    return note.capsLock ? "Caps Lock is on" : "";
                }
                textFormat: Text.PlainText
                color: surface.ink
                font.weight: Tokens.weightMedium
                elide: Text.ElideRight
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(surface.height * 0.07)
            spacing: 12
            opacity: surface.lockScreen.active ? 1 : 0
            visible: opacity > 0

            Behavior on opacity { FadeAnimation {} }

            Repeater {
                model: ["suspend", "reboot", "shutdown"]

                RoundButton {
                    required property string modelData

                    implicitWidth: 48
                    filled: true
                    restColor: Theme.background
                    border.width: Tokens.borderWidth
                    border.color: Theme.line
                    glyph: Session.action(modelData).icon
                    onClicked: surface.lockScreen.ask(modelData, surface.screenName)
                }
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: surface.asking
        onActiveChanged: if (!active) password.takeFocus()

        sourceComponent: DialogCard {
            readonly property var action: Session.action(surface.lockScreen.asking)

            glyph: action ? action.icon : ""
            title: action ? action.question : ""
            message: action ? action.details : ""
            acceptLabel: action ? action.label : ""
            busy: Session.busy
            onCancelled: surface.lockScreen.stopAsking()
            onAccepted: Session.run(surface.lockScreen.asking)

            ErrorNote {
                text: Session.error
            }
        }
    }
}
