import QtQuick
import qs.components
import qs.core
import qs.modules.notifications
import qs.services
import qs.style

// The open notch: the output's volume, the week and a few switches; the notifications; or the
// music.
Item {
    id: root

    property bool active: false
    readonly property bool dragging: volume.dragging || media.dragging

    readonly property int headerHeight: 38
    readonly property int padding: 14
    readonly property var device: AudioStatus.sink

    component Tab: Rectangle {
        id: tab

        property string key: ""
        property string glyph: ""
        property string label: ""
        readonly property bool current: Notch.tab === tab.key

        // three of them have to end before the time, whatever the count is
        implicitWidth: Math.ceil(tabContent.implicitWidth) + (Media.available ? 18 : 26)
        implicitHeight: 27
        radius: height / 2
        color: tab.current ? Theme.control : (tabMouse.containsMouse ? Theme.card : "transparent")

        Behavior on color { ColorFade {} }

        Row {
            id: tabContent
            anchors.centerIn: parent
            spacing: 8

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                text: tab.glyph
                font.pixelSize: 17
            }

            UiText {
                anchors.verticalCenter: parent.verticalCenter
                text: tab.label
                font.weight: Tokens.weightMedium
            }
        }

        MouseArea {
            id: tabMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Notch.tab = tab.key
        }
    }

    // a square switch; `checked` fills it
    component Square: Rectangle {
        id: square

        property string glyph: ""
        property bool checked: false

        signal clicked()

        radius: 15
        color: square.checked ? Theme.accent : (squareMouse.containsMouse ? Theme.control : Theme.card)
        scale: squareMouse.pressed ? 0.94 : 1

        Behavior on color { ColorFade {} }
        Behavior on scale { FadeAnimation {} }

        Icon {
            anchors.centerIn: parent
            text: square.glyph
            color: square.checked ? Theme.accentText : Theme.text
        }

        MouseArea {
            id: squareMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: square.clicked()
        }
    }

    Item {
        id: header
        x: root.padding
        width: parent.width - root.padding * 2
        height: root.headerHeight

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Tab {
                key: "panel"
                glyph: Icons.panel
                label: "Panel"
            }

            Tab {
                key: "notifications"
                glyph: Icons.bell
                label: "Notifications" + (NotificationService.history.length > 0 ? " " + NotificationService.history.length : "")
            }

            Tab {
                visible: Media.available
                key: "media"
                glyph: Icons.musicNote
                label: "Media"
            }
        }

        NotchTime {
            anchors.centerIn: parent
            font.pixelSize: Tokens.fontXLarge
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            SoftButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: Notch.tab === "notifications" && NotificationService.history.length > 0
                implicitHeight: 28
                fontSize: Tokens.fontSmall
                glyph: Icons.clearAll
                label: "Clear all"
                onClicked: NotificationService.clearAll()
            }

            RoundButton {
                glyph: Icons.wallpaper
                onClicked: Windows.openWallpaper()
            }

            RoundButton {
                glyph: Icons.settings
                onClicked: Windows.openSettings("")
            }

            RoundButton {
                glyph: Icons.power
                onClicked: Windows.openPower("shutdown")
            }
        }
    }

    Row {
        id: cards

        x: root.padding
        y: root.headerHeight
        width: parent.width - root.padding * 2
        height: parent.height - root.headerHeight - root.padding
        visible: Notch.tab === "panel"
        spacing: 10

        Rectangle {
            id: soundCard
            width: 264
            height: parent.height
            radius: Tokens.radiusCard
            color: Theme.card

            Row {
                id: deviceName
                x: 14
                y: 12
                width: parent.width - 28
                spacing: 8

                Icon {
                    id: deviceGlyph
                    text: AudioStatus.hasSink ? AudioStatus.deviceIcon(root.device) : Icons.volumeOff
                }

                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - deviceGlyph.width - parent.spacing
                    text: AudioStatus.hasSink ? AudioStatus.nodeLabel(root.device) : "No sound output"
                    textFormat: Text.PlainText
                    font.weight: Tokens.weightMedium
                    elide: Text.ElideRight
                }
            }

            SliderRow {
                id: volume
                x: 14
                anchors.top: deviceName.bottom
                anchors.topMargin: 7
                width: parent.width - 28
                glyph: AudioStatus.volumeIcon
                ready: AudioStatus.hasSink
                muted: AudioStatus.muted
                level: AudioStatus.volume
                onMuteToggled: AudioStatus.toggleMute()
                onLevelMoved: function(level) { AudioStatus.setVolume(level); }
            }

            // the outputs, one click away
            Segmented {
                x: 14
                anchors.top: volume.bottom
                anchors.topMargin: 8
                visible: AudioStatus.outputs.length > 1
                current: root.device ? root.device.id : undefined
                options: (root.active ? AudioStatus.outputs.slice(0, 5) : []).map(function(node) {
                    return { key: node.id, glyph: AudioStatus.deviceIcon(node), node: node };
                })
                onPicked: function(key) {
                    AudioStatus.selectOutput(AudioStatus.outputs.find(function(node) { return node.id === key; }));
                }
            }
        }

        Rectangle {
            width: parent.width - soundCard.width - squares.width - parent.spacing * 2
            height: parent.height
            radius: Tokens.radiusCard
            color: Theme.card

            Column {
                anchors.centerIn: parent
                width: parent.width - 28
                spacing: 14

                // the week around today opens the calendar
                Item {
                    width: parent.width
                    height: 40

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -6
                        radius: Tokens.radiusRow
                        color: weekMouse.containsMouse ? Theme.cardHover : "transparent"

                        Behavior on color { ColorFade {} }
                    }

                    UiText {
                        id: month
                        anchors.verticalCenter: parent.verticalCenter
                        text: Clock.format(Clock.date, "MMM")
                        font.pixelSize: Tokens.fontGlyph
                        font.weight: Tokens.weightStrong
                    }

                    Row {
                        id: week
                        anchors.left: month.right
                        anchors.leftMargin: 12
                        anchors.right: parent.right
                        height: parent.height

                        Repeater {
                            model: 7

                            delegate: Item {
                                id: day

                                required property int index
                                readonly property bool today: day.index === 3
                                readonly property date date: new Date(Clock.date.getFullYear(), Clock.date.getMonth(),
                                    Clock.date.getDate() - 3 + day.index)

                                width: week.width / 7
                                height: week.height

                                Column {
                                    anchors.bottom: parent.bottom
                                    anchors.horizontalCenter: parent.horizontalCenter

                                    UiText {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: Clock.format(day.date, "ddd").slice(0, day.today ? 3 : 1).toUpperCase()
                                        color: day.today ? Theme.text : Theme.secondaryText
                                        font.pixelSize: Tokens.fontCaption
                                        font.weight: Tokens.weightMedium
                                    }

                                    UiText {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        text: Clock.format(day.date, "dd")
                                        font.pixelSize: day.today ? Tokens.fontHeadline : Tokens.fontDefault
                                        font.weight: day.today ? Tokens.weightStrong : Tokens.weightMedium
                                        lineHeight: day.today ? 0.95 : 1
                                    }
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: weekMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const calendar = Screens.focused("calendar");
                            if (calendar)
                                Popups.toggle(calendar);
                        }
                    }
                }

                Item {
                    id: latest

                    readonly property var entry: NotificationService.history[0] || null

                    width: parent.width
                    height: 20

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 8

                        Icon {
                            id: latestGlyph
                            text: latest.entry ? Icons.bell : Icons.check
                            color: latestText.color
                        }

                        UiText {
                            id: latestText
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, latest.width - latestGlyph.width - 8)
                            text: latest.entry ? latest.entry.appLabel + ": " + latest.entry.title : "No notifications"
                            textFormat: Text.PlainText
                            color: latestMouse.containsMouse ? Theme.text : Theme.secondaryText
                            font.pixelSize: Tokens.fontBody
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: latestMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Notch.tab = "notifications"
                    }
                }
            }
        }

        Grid {
            id: squares

            readonly property real cellWidth: (width - spacing) / 2
            readonly property real cellHeight: (height - spacing) / 2

            width: 104
            height: parent.height
            columns: 2
            spacing: 8

            Square {
                width: squares.cellWidth
                height: squares.cellHeight
                glyph: Theme.dark ? Icons.moon : Icons.sun
                checked: Theme.dark
                onClicked: Theme.toggle()
            }

            Square {
                width: squares.cellWidth
                height: squares.cellHeight
                glyph: NotificationService.doNotDisturb ? Icons.bellOff : Icons.bell
                checked: NotificationService.doNotDisturb
                onClicked: NotificationService.doNotDisturb = !NotificationService.doNotDisturb
            }

            Square {
                width: squares.cellWidth
                height: squares.cellHeight
                glyph: Icons.monitor
                onClicked: Windows.openSettings("displays")
            }

            Square {
                width: squares.cellWidth
                height: squares.cellHeight
                glyph: Network.icon
                onClicked: Windows.openSettings("network")
            }
        }
    }

    NotificationList {
        x: root.padding
        y: root.headerHeight
        width: parent.width - root.padding * 2
        height: parent.height - root.headerHeight - root.padding
        visible: Notch.tab === "notifications"
        spacing: 6
    }

    NotchMedia {
        id: media
        x: root.padding
        y: root.headerHeight
        width: parent.width - root.padding * 2
        height: parent.height - root.headerHeight - root.padding
        visible: Notch.tab === "media"
    }
}
