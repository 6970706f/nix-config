import QtQuick
import qs.components
import qs.services
import qs.style

// The notch's Media tab: the track, where it is and its controls.
Rectangle {
    id: root

    readonly property bool dragging: progress.pressed

    readonly property int inset: 12

    function formatTime(seconds) {
        const total = Math.max(0, Math.floor(seconds));
        const minutes = Math.floor(total / 60);
        const rest = String(total % 60).padStart(2, "0");
        if (minutes < 60)
            return minutes + ":" + rest;
        return Math.floor(minutes / 60) + ":" + String(minutes % 60).padStart(2, "0") + ":" + rest;
    }

    radius: Tokens.radiusCard
    color: Theme.card

    component TimeText: UiText {
        color: Theme.secondaryText
        font.pixelSize: Tokens.fontSmall
        font.weight: Tokens.weightMedium
        font.features: ({ tnum: 1 })
    }

    NotchCover {
        id: cover
        x: root.inset
        y: root.inset
        width: height
        height: parent.height - root.inset * 2
        radius: Tokens.radiusField
        glyphSize: 44
    }

    Item {
        anchors.left: cover.right
        anchors.leftMargin: 18
        anchors.right: parent.right
        anchors.rightMargin: 18
        anchors.verticalCenter: parent.verticalCenter
        height: 90

        Column {
            anchors.left: parent.left
            anchors.right: buttons.left
            anchors.rightMargin: 18
            anchors.verticalCenter: buttons.verticalCenter
            spacing: 2

            UiText {
                width: parent.width
                text: Media.title
                textFormat: Text.PlainText
                font.pixelSize: Tokens.fontHeadline
                font.weight: Tokens.weightStrong
                elide: Text.ElideRight
                maximumLineCount: 1
            }

            UiText {
                width: parent.width
                visible: text.length > 0
                text: Media.artist
                textFormat: Text.PlainText
                color: Theme.secondaryText
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        Row {
            id: buttons
            anchors.right: parent.right
            height: 44
            spacing: 6

            RoundButton {
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 36
                enabled: Media.canGoPrevious
                glyph: Icons.previous
                filledGlyph: true
                glyphSize: Tokens.fontGlyph
                onClicked: Media.previous()
            }

            RoundButton {
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 44
                enabled: Media.canToggle
                filled: true
                restColor: Theme.accent
                hoverColor: Theme.accent
                glyphColor: Theme.accentText
                glyph: Media.playing ? Icons.pause : Icons.play
                filledGlyph: true
                glyphSize: Tokens.fontDisplaySmall
                onClicked: Media.toggle()
            }

            RoundButton {
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 36
                enabled: Media.canGoNext
                glyph: Icons.next
                filledGlyph: true
                glyphSize: Tokens.fontGlyph
                onClicked: Media.next()
            }
        }

        TimeText {
            id: elapsed
            anchors.left: parent.left
            anchors.verticalCenter: progress.verticalCenter
            // as wide as the length, so the bar holds still while it counts
            width: Math.max(implicitWidth, total.implicitWidth)
            visible: Media.hasPosition
            text: root.formatTime(progress.pressed ? progress.value * Media.length : Media.position)
        }

        SoftSlider {
            id: progress

            property real target: -1

            anchors.left: elapsed.visible ? elapsed.right : parent.left
            anchors.leftMargin: elapsed.visible ? 12 : 0
            anchors.right: total.visible ? total.left : parent.right
            anchors.rightMargin: total.visible ? 12 : 0
            anchors.bottom: parent.bottom
            stepSize: 0
            enabled: Media.canSeek
            onMoved: progress.target = progress.value
            // once, where the pointer lets go: a player would play every step on the way
            onPressedChanged: {
                if (!progress.pressed && progress.target >= 0)
                    Media.seek(progress.target * Media.length);
                progress.target = -1;
            }

            Binding on value {
                when: !progress.pressed
                value: Media.hasLength ? Math.min(1, Media.position / Media.length) : 0
                restoreMode: Binding.RestoreNone
            }
        }

        TimeText {
            id: total
            anchors.right: parent.right
            anchors.verticalCenter: progress.verticalCenter
            visible: Media.hasLength
            text: root.formatTime(Media.length)
        }
    }
}
