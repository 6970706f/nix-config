import Quickshell
import QtQuick
import QtQuick.Controls
import qs.components
import qs.config
import qs.core
import qs.modules.settings.pages
import qs.style

// The settings app: the pages of core/Windows.settingsPages on a side menu. Structural config
// (monitors, fonts, apps, palettes) stays in Nix.
FloatingWindow {
    id: window

    readonly property var page: Windows.settingsPages.find(function(page) { return page.key === Windows.settingsPage; })
        || Windows.settingsPages[0]
    readonly property bool declared: !window.ownPages[window.page.key]
    readonly property var ownPages: ({
        network: networkPage,
        sound: soundPage,
        notifications: notificationsPage,
        appearance: appearancePage,
        displays: displaysPage
    })

    title: "Shell settings"
    implicitWidth: 1120
    implicitHeight: 760
    minimumSize: Qt.size(820, 480)
    color: Theme.background

    onVisibleChanged: {
        if (!window.visible)
            Windows.settingsOpen = false;
    }

    Shortcut {
        sequence: "Escape"
        onActivated: Windows.settingsOpen = false
    }

    Component {
        id: networkPage
        NetworkPage {}
    }

    Component {
        id: soundPage
        SoundPage {}
    }

    Component {
        id: notificationsPage
        NotificationsPage {}
    }

    Component {
        id: appearancePage
        AppearancePage {}
    }

    Component {
        id: displaysPage
        DisplaysPage {}
    }

    Component {
        id: schemaPage
        SchemaPage {
            group: window.page.key
        }
    }

    Column {
        id: side
        x: 12
        y: 22
        width: 212
        spacing: 3

        Row {
            leftPadding: 13
            bottomPadding: 11
            spacing: 11

            NixLogo {
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: 28
                color: Theme.text
            }

            UiText {
                anchors.verticalCenter: parent.verticalCenter
                text: "Shell"
                font.pixelSize: Tokens.fontHeadline
                font.weight: Tokens.weightStrong
            }
        }

        Repeater {
            model: Windows.settingsPages

            delegate: Rectangle {
                id: entry

                required property var modelData
                readonly property bool current: entry.modelData.key === window.page.key

                width: side.width
                height: 38
                radius: Tokens.radiusField
                color: {
                    if (entry.current)
                        return Theme.control;
                    return entryMouse.containsMouse ? Theme.card : "transparent";
                }

                Behavior on color { ColorFade {} }

                Icon {
                    id: entryIcon
                    x: 13
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.modelData.glyph
                }

                UiText {
                    anchors.left: entryIcon.right
                    anchors.leftMargin: 13
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.modelData.title
                    font.weight: entry.current ? Tokens.weightMedium : Tokens.weightRegular
                }

                MouseArea {
                    id: entryMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Windows.settingsPage = entry.modelData.key
                }
            }
        }
    }

    ScrollView {
        id: scroll
        anchors.left: side.right
        anchors.leftMargin: 12
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        contentWidth: availableWidth
        contentHeight: body.height
        clip: true

        Column {
            id: body
            x: 28
            width: scroll.availableWidth - 56
            topPadding: 26
            bottomPadding: 40

            UiText {
                text: window.page.title
                font.pixelSize: Tokens.fontDisplaySmall
                font.weight: Tokens.weightStrong
            }

            UiText {
                topPadding: 2
                bottomPadding: 20
                text: window.declared
                    ? "Saved to " + Host.settingsFile.replace(String(Quickshell.env("HOME") || ""), "~")
                    : window.page.details
                color: Theme.secondaryText
            }

            // why the file is read-only, or which saved values were ignored
            Card {
                visible: Settings.problems.length > 0
                padding: 16

                ErrorNote {
                    text: Settings.problems.join("\n")
                }
            }

            Item {
                width: 1
                height: Settings.problems.length > 0 ? 9 : 0
            }

            Loader {
                width: parent.width
                sourceComponent: window.ownPages[window.page.key] || schemaPage
                onLoaded: scroll.contentItem.contentY = 0
            }
        }
    }

    RoundButton {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 16
        filled: true
        glyph: Icons.close
        onClicked: Windows.settingsOpen = false
    }
}
