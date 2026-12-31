import QtQuick
import qs.components
import qs.services
import qs.style

// Sound outputs or inputs, the one in use on the accent; a click switches.
Column {
    id: root

    property bool sinks: true
    readonly property var nodes: root.sinks ? AudioStatus.outputs : AudioStatus.inputs
    readonly property var current: root.sinks ? AudioStatus.sink : AudioStatus.source

    width: parent ? parent.width : 0

    Repeater {
        model: root.nodes

        delegate: ListRow {
            id: row

            required property var modelData

            glyph: AudioStatus.deviceIcon(row.modelData)
            title: AudioStatus.nodeLabel(row.modelData)
            selected: !!root.current && root.current.id === row.modelData.id
            onClicked: {
                if (root.sinks)
                    AudioStatus.selectOutput(row.modelData);
                else
                    AudioStatus.selectInput(row.modelData);
            }

            Icon {
                visible: row.selected
                text: Icons.check
                color: row.contentColor
            }
        }
    }

    EmptyNote {
        visible: root.nodes.length === 0
        text: root.sinks ? "No sound output" : "No microphone"
    }
}
