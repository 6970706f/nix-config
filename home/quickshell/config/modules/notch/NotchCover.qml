import Quickshell.Widgets
import QtQuick
import qs.components
import qs.services
import qs.style

// The track's cover, or a note while there is none.
ClippingRectangle {
    id: root

    property alias glyphSize: note.font.pixelSize

    color: Theme.control

    Icon {
        id: note
        anchors.centerIn: parent
        visible: image.status !== Image.Ready
        text: Icons.musicNote
    }

    Image {
        id: image
        anchors.fill: parent
        source: Media.cover
        // the same at every size, so a cover that comes from the network is fetched once
        sourceSize: Qt.size(256, 256)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        mipmap: true
    }
}
