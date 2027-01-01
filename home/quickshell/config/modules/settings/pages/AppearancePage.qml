import Quickshell.Widgets
import QtQuick
import qs.components
import qs.config
import qs.core
import qs.modules.settings
import qs.services
import qs.style

Column {
    id: root

    readonly property string wallpaper: Wallpapers.current[Screens.focusedName] || ""

    width: parent ? parent.width : 0
    spacing: 9

    // ready by the time the switch is clicked
    Component.onCompleted: Wallpapers.updateCopies(root.wallpaper)

    // a small desktop in the palette of that mode
    component ModePreview: Item {
        id: preview

        property string mode: ""
        property string label: ""
        readonly property var palette: Host.theme.palettes[preview.mode]
        readonly property bool current: Theme.dark === (preview.mode === "dark")

        width: 140
        height: 82 + 8 + name.height

        ClippingRectangle {
            id: picture
            width: 140
            height: 82
            radius: Tokens.radiusField
            color: Theme.control

            Image {
                anchors.fill: parent
                source: Wallpapers.url(root.wallpaper)
                sourceSize.height: 164
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                layer.enabled: WallpaperFilter.active
                layer.effect: WallpaperEffect {}
            }

            Rectangle {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: parent.width * 0.82
                height: parent.height * 0.8
                topLeftRadius: Tokens.radiusField
                color: preview.palette.background

                Grid {
                    x: 9
                    y: 9
                    columns: 2
                    spacing: 5

                    Repeater {
                        model: 4

                        Rectangle {
                            required property int index
                            width: 46
                            height: 16
                            radius: 6
                            color: index === 0 ? preview.palette.accent : preview.palette.control
                        }
                    }
                }
            }
        }

        Rectangle {
            anchors.fill: picture
            anchors.margins: -2
            radius: picture.radius + 2
            color: "transparent"
            border.width: 2
            border.color: {
                if (preview.current)
                    return Theme.accent;
                return previewMouse.containsMouse ? Theme.control : "transparent";
            }
        }

        UiText {
            id: name
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: picture.bottom
            anchors.topMargin: 8
            text: preview.label
            color: preview.current ? Theme.text : Theme.secondaryText
            font.weight: preview.current ? Tokens.weightMedium : Tokens.weightRegular
        }

        MouseArea {
            id: previewMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Theme.setMode(preview.mode)
        }
    }

    SectionTitle {
        text: "Theme"
    }

    Card {
        padding: 18

        Row {
            spacing: 14

            ModePreview {
                mode: "dark"
                label: "Black"
            }

            ModePreview {
                mode: "light"
                label: "White"
            }
        }
    }

    SettingCard {
        glyph: Icons.wallpaper
        title: "Wallpaper"
        subtitle: Wallpapers.fileName(root.wallpaper)
        error: Wallpapers.error

        SoftButton {
            label: "Choose"
            onClicked: Windows.openWallpaper()
        }
    }

    SettingRow {
        key: "wallpaper.blackAndWhite"
        glyph: Icons.appearance
    }
}
