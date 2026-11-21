import QtQuick
import qs.style

// A one-line text field in the shell's style: square 1px outline that turns accent on focus,
// like the network and bluetooth password fields. `committed` fires on Enter and when focus
// leaves with the text changed.
Rectangle {
    id: root

    property alias text: input.text
    property alias input: input
    property string placeholder: ""
    property bool invalid: false

    signal committed(string text)

    implicitWidth: 220
    implicitHeight: 32
    color: Theme.background
    border.width: Tokens.borderWidth
    border.color: root.invalid ? Theme.error : (input.activeFocus ? Theme.accent : Theme.border)

    property string lastCommitted: ""

    function commit() {
        if (input.text === root.lastCommitted)
            return;
        root.lastCommitted = input.text;
        root.committed(input.text);
    }

    TextInput {
        id: input

        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        selectByMouse: true
        color: Theme.text
        selectionColor: Theme.accent
        selectedTextColor: Theme.accentText
        font.family: Theme.fontFamily
        font.weight: Theme.fontWeight
        font.pixelSize: Tokens.fontBody
        renderType: Text.NativeRendering

        Component.onCompleted: root.lastCommitted = input.text
        onAccepted: root.commit()
        onActiveFocusChanged: if (!activeFocus) root.commit()

        UiText {
            anchors.fill: parent
            visible: input.text.length === 0 && !input.activeFocus
            text: root.placeholder
            color: Theme.mutedText
            font.pixelSize: Tokens.fontBody
        }
    }
}
