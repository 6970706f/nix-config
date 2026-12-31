import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.components
import qs.core
import qs.modules.notifications
import qs.services
import qs.style

// The notch: hangs from the top edge of a screen and grows into what it has to show. At rest,
// the time, between the cover and a few bars while music plays; a notice or the volume for a
// moment; a notification until its time is up; and the panel while the pointer is on it. What it
// shows is decided by core/Notch and NotificationService, and notices and notifications only
// appear on the focused monitor.
//
// The window always has the size of the largest state and takes clicks only where the shape is,
// so what's animated is an item: resizing a layer surface every frame would stutter.
PanelWindow {
    id: root

    required property var modelData
    screen: modelData
    required property bool locked

    readonly property string screenName: root.modelData.name
    readonly property bool focusedScreen: root.screenName === Screens.focusedName
    readonly property bool covered: Screens.fullscreenOn(root.screenName)

    readonly property int cornerSize: 10
    // wider only when what is beside the time needs it, on both sides to keep it in the middle
    readonly property int idleWidth: Math.max(150, Math.ceil(time.width + (status.width + 20) * 2))
    readonly property int idleHeight: Tokens.barHeight
    readonly property int openWidth: Math.min(780, root.modelData.width - 40)
    readonly property int openHeight: 190
    readonly property int toastWidth: Math.min(460, root.modelData.width - 40)
    readonly property int noticeWidth: Math.max(330, Math.min(456, root.modelData.width * 0.38))

    readonly property string mode: {
        const notice = root.focusedScreen ? Notch.notice : null;
        if (Notch.openOn === root.screenName && !root.covered)
            return "open";
        // over a notification too: a critical one can stay for hours
        if (notice && notice.level >= 0)
            return "level";
        if (root.focusedScreen && NotificationService.toast)
            return "toast";
        return notice && !root.covered ? "notice" : "idle";
    }

    // the last ones shown, which stay drawn while the shape closes
    property var shownNotice: null
    property var shownToast: null

    readonly property var notice: Notch.notice
    readonly property var toast: NotificationService.toast
    onNoticeChanged: if (root.notice) root.shownNotice = root.notice
    onToastChanged: if (root.toast) root.shownToast = root.toast

    anchors.top: true
    implicitWidth: root.openWidth + root.cornerSize * 2
    implicitHeight: Math.max(root.openHeight, toastLayer.height)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    // unmapped, not just empty, under a fullscreen application: a surface on top of it could
    // keep a game from being shown directly. It comes back for a notification or the volume
    visible: !root.covered || root.mode !== "idle" || shape.height > root.idleHeight + 1

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:notch"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region { item: shape }

    Component.onCompleted: Screens.register(root.screenName, "notch", root)
    Component.onDestruction: Screens.unregister(root.screenName, "notch", root)

    onCoveredChanged: if (root.covered && Notch.openOn === root.screenName) Notch.close()

    // a slow wave across three bars; it doesn't listen to the music
    component Bars: Row {
        id: bars

        property bool running: false
        property real phase: 0
        property real swing: bars.running ? 1 : 0

        spacing: 3
        height: 14

        Behavior on swing { MoveAnimation {} }

        // 30 steps a second are smooth at this size, and cost the same on a 144 Hz monitor
        Timer {
            interval: 33
            repeat: true
            running: bars.running
            onTriggered: bars.phase = (bars.phase + Math.PI * 2 * interval / 1400) % (Math.PI * 2)
        }

        Repeater {
            model: 3

            delegate: Rectangle {
                required property int index

                // not an anchor, which would round it to whole pixels and shake
                y: (bars.height - height) / 2
                width: 3
                height: 4 + 9 * bars.swing * (0.5 + 0.5 * Math.sin(bars.phase - index * 1.1))
                radius: width / 2
                color: Theme.text
            }
        }
    }

    Item {
        id: shape

        readonly property bool rounded: root.mode === "open" || root.mode === "toast"

        anchors.horizontalCenter: parent.horizontalCenter
        width: {
            switch (root.mode) {
            case "open": return root.openWidth;
            case "toast": return root.toastWidth;
            case "notice":
            case "level": return root.noticeWidth;
            }
            return root.idleWidth;
        }
        height: {
            if (root.mode === "open")
                return root.openHeight;
            return root.mode === "toast" ? toastLayer.height : root.idleHeight;
        }

        Behavior on width { MoveAnimation {} }
        Behavior on height { MoveAnimation {} }

        HoverHandler {
            id: hover
            onHoveredChanged: {
                if (NotificationService.toast && root.focusedScreen)
                    NotificationService.toast.hovered = hover.hovered && root.mode === "toast";
                if (hover.hovered) {
                    leaveDelay.stop();
                    if (root.mode !== "toast")
                        openDelay.restart();
                } else {
                    openDelay.stop();
                    leaveDelay.restart();
                }
            }
        }

        Timer {
            id: openDelay
            interval: 50
            onTriggered: {
                // on the cover the notch waits for a click, which opens another tab
                if (coverMouse.containsMouse)
                    return;
                if (!Popups.active && !root.covered && Notch.openOn !== root.screenName)
                    Notch.open(root.screenName, "");
            }
        }

        Timer {
            id: leaveDelay
            interval: 160
            onTriggered: {
                if (Notch.openOn !== root.screenName)
                    return;
                // the pointer can slip out while it drags the volume
                if (panel.dragging)
                    leaveDelay.restart();
                else
                    Notch.close();
            }
        }

        ConcaveCorner {
            x: -width
            radius: root.cornerSize
        }

        ConcaveCorner {
            x: parent.width
            radius: root.cornerSize
            flipX: true
        }

        Rectangle {
            anchors.fill: parent
            color: Theme.background
            bottomLeftRadius: shape.rounded ? Tokens.radiusPanel : 13
            bottomRightRadius: bottomLeftRadius

            Behavior on bottomLeftRadius { MoveAnimation {} }
        }

        Item {
            anchors.fill: parent
            clip: true

            NotchLayer {
                mode: root.mode
                shownIn: "idle"
                width: root.idleWidth
                height: root.idleHeight

                Icon {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !Notch.mediaShown && (NotificationService.doNotDisturb || NotificationService.unreadCount > 0)
                    text: NotificationService.doNotDisturb ? Icons.doNotDisturb : Icons.bell
                    filled: true
                    font.pixelSize: Tokens.iconSmall
                }

                NotchTime {
                    id: time
                    anchors.centerIn: parent
                }

                Row {
                    id: status
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Notch.mediaShown && NotificationService.doNotDisturb
                        text: Icons.doNotDisturb
                        filled: true
                        font.pixelSize: Tokens.iconSmall
                    }

                    UiText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: NotificationService.unreadCount > 0
                        text: NotificationService.unreadCount > 99 ? "99+" : NotificationService.unreadCount
                        font.pixelSize: Tokens.fontSmall
                        font.weight: Tokens.weightStrong
                    }

                    Bars {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Notch.mediaShown && !NotificationService.doNotDisturb && NotificationService.unreadCount === 0
                        running: visible && Media.playing && root.visible && !root.locked
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Notch.open(root.screenName, "")
                }

                NotchCover {
                    x: 6
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Notch.mediaShown
                    width: 22
                    height: 22
                    radius: Tokens.radiusSmall
                    glyphSize: Tokens.iconSmall

                    MouseArea {
                        id: coverMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: if (!coverMouse.containsMouse && hover.hovered) openDelay.restart()
                        onClicked: Notch.open(root.screenName, "media")
                    }
                }
            }

            NotchNotice {
                mode: root.mode
                shownIn: "notice level"
                width: root.noticeWidth
                height: root.idleHeight
                notice: root.shownNotice
            }

            NotchLayer {
                mode: root.mode
                id: toastLayer
                shownIn: "toast"
                width: root.toastWidth
                height: toastCard.height + 30

                MouseArea {
                    anchors.fill: parent
                    onClicked: if (root.toast) NotificationService.hidePopup(root.toast)
                }

                NotificationCard {
                    id: toastCard
                    x: 16
                    y: 14
                    width: parent.width - 32
                    entry: root.shownToast
                    showTime: false
                    onCloseRequested: if (root.toast) NotificationService.hidePopup(root.toast)
                }
            }

            NotchLayer {
                mode: root.mode
                shownIn: "open"
                width: root.openWidth
                height: root.openHeight

                NotchPanel {
                    id: panel
                    anchors.fill: parent
                    // nothing to update while it's closed
                    active: root.mode === "open"
                }
            }
        }
    }
}
