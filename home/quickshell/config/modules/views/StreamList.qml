import Quickshell
import QtQuick
import qs.components
import qs.services
import qs.style

// The applications playing sound, each with its own volume.
Column {
    id: root

    width: parent ? parent.width : 0

    Repeater {
        // by id, so a drag survives another application starting to play
        model: ScriptModel {
            values: AudioStatus.streams.map(function(node) { return node.id; })
        }

        delegate: Item {
            id: row

            required property var modelData
            readonly property var node: AudioStatus.streams.find(function(node) { return node.id === row.modelData; }) || null
            readonly property bool ready: AudioStatus.nodeReady(row.node)
            readonly property real volume: row.ready ? row.node.audio.volume : 0
            readonly property bool muted: row.ready && row.node.audio.muted

            width: root.width
            height: 52

            AppIcon {
                id: icon
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                icon: row.node ? AudioStatus.applicationIcon(row.node) : ""
                glyph: Icons.musicNote
            }

            UiText {
                anchors.left: icon.right
                anchors.leftMargin: 12
                anchors.right: muteButton.left
                anchors.rightMargin: 12
                y: 5
                text: row.node ? AudioStatus.applicationName(row.node) : ""
                textFormat: Text.PlainText
                font.pixelSize: Tokens.fontBody
                elide: Text.ElideRight
            }

            SoftSlider {
                id: slider
                anchors.left: icon.right
                anchors.leftMargin: 12
                anchors.right: percent.left
                anchors.rightMargin: 12
                y: 23
                enabled: row.ready
                opacity: row.muted || !row.ready ? 0.4 : 1
                onMoved: AudioStatus.setNodeVolume(row.node, value)

                Binding on value {
                    when: !slider.pressed
                    value: row.volume
                }
            }

            UiText {
                id: percent
                anchors.right: muteButton.left
                anchors.rightMargin: 12
                anchors.verticalCenter: slider.verticalCenter
                width: 38
                horizontalAlignment: Text.AlignRight
                text: Math.round(row.volume * 100) + "%"
                font.pixelSize: Tokens.fontBody
                font.weight: Tokens.weightMedium
            }

            RoundButton {
                id: muteButton
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                glyph: AudioStatus.levelIcon(row.ready, row.volume, row.muted)
                onClicked: AudioStatus.toggleNodeMute(row.node)
            }
        }
    }

    EmptyNote {
        visible: AudioStatus.streams.length === 0
        text: "No app is playing sound"
    }
}
