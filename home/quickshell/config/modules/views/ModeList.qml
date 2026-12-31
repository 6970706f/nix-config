import QtQuick
import qs.components
import qs.services
import qs.style

// The resolutions of one monitor. Choosing one applies it and asks whether to keep it
// (modules/dialogs/DisplayDialog); the refresh rate and the scale are in the settings.
Column {
    id: root

    property string monitorName: ""
    readonly property var monitor: Displays.monitor(root.monitorName)

    width: parent ? parent.width : 0

    Component.onCompleted: Displays.refresh()

    Repeater {
        // the small ones are only useful for old games, and those switch by themselves
        model: root.monitor ? root.monitor.modes.filter(function(mode) {
            return mode.height >= 720 || Displays.sameSize(mode, root.monitor);
        }) : []

        delegate: ListRow {
            id: row

            required property var modelData
            required property int index

            glyph: Icons.monitor
            title: Displays.sizeLabel(row.modelData)
            selected: Displays.sameSize(row.modelData, root.monitor)
            onClicked: Displays.apply(root.monitor.name, { width: row.modelData.width, height: row.modelData.height })

            UiText {
                text: row.index === 0 ? "Recommended" : Displays.aspectLabel(row.modelData)
                color: row.selected ? Theme.accentSecondaryText : Theme.secondaryText
                font.pixelSize: Tokens.fontSmall
            }
        }
    }

    ErrorNote {
        x: 12
        width: root.width - 24
        text: Displays.error
    }

    EmptyNote {
        visible: !root.monitor
        text: "Hyprland didn't list this monitor"
    }
}
