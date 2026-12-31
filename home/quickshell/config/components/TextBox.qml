import QtQuick
import qs.style

// A one-line text field. `committed` fires on Enter and when focus leaves with the text
// changed; `submitted` only on Enter. `secret` hides what is typed and offers a button to
// show it.
Rectangle {
    id: root

    property alias text: input.text
    property alias input: input
    property string placeholder: ""
    property bool invalid: false
    property bool secret: false
    property bool revealed: false

    signal committed(string text)
    signal submitted(string text)

    implicitWidth: 220
    implicitHeight: 38
    radius: Tokens.radiusField
    color: Theme.control
    border.width: input.activeFocus || root.invalid ? 2 : 0
    border.color: root.invalid ? Theme.text : Theme.accent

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
        anchors.leftMargin: 12
        anchors.rightMargin: root.secret ? 40 : 12
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        selectByMouse: true
        color: Theme.text
        selectionColor: Theme.accent
        selectedTextColor: Theme.accentText
        font.family: Theme.fontFamily
        font.pixelSize: Tokens.fontDefault
        renderType: Text.NativeRendering
        echoMode: root.secret && !root.revealed ? TextInput.Password : TextInput.Normal
        inputMethodHints: root.secret ? Qt.ImhSensitiveData | Qt.ImhNoPredictiveText : Qt.ImhNone

        Component.onCompleted: root.lastCommitted = input.text
        onAccepted: {
            root.commit();
            root.submitted(input.text);
        }
        onActiveFocusChanged: if (!activeFocus) root.commit()

        UiText {
            anchors.fill: parent
            visible: input.text.length === 0
            text: root.placeholder
            color: Theme.secondaryText
            elide: Text.ElideRight
        }
    }

    RoundButton {
        anchors.right: parent.right
        anchors.rightMargin: 5
        anchors.verticalCenter: parent.verticalCenter
        visible: root.secret
        implicitWidth: 28
        glyph: root.revealed ? Icons.hidden : Icons.visible
        onClicked: {
            root.revealed = !root.revealed;
            input.forceActiveFocus();
        }
    }
}
