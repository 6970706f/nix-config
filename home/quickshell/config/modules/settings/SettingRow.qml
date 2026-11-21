import QtQuick
import qs.components
import qs.config
import qs.style

// One setting: its label and description, a control for its type, and a reset button while it
// differs from the default. Every change goes through Settings.set(), so the validation and
// the error text are the same as over IPC.
Item {
    id: row

    required property string key
    readonly property var spec: Settings.schema[row.key]
    readonly property var value: Settings.values[row.key]
    readonly property bool overridden: Settings.stored[row.key] !== undefined
    property string error: ""

    readonly property bool textual: ["int", "number", "string"].indexOf(row.spec.type) >= 0

    width: parent ? parent.width : 0
    implicitHeight: Math.max(labels.implicitHeight, controls.implicitHeight) + 20

    function apply(next) {
        row.error = Settings.set(row.key, next);
        if (row.error.length === 0)
            row.syncText();
    }

    function applyText(text) {
        if (row.spec.type === "string") {
            row.apply(text);
            return;
        }
        const number = Number(text.trim());
        if (text.trim().length === 0 || isNaN(number))
            row.error = "expected a number";
        else
            row.apply(number);
    }

    function listText(value) {
        return (value || []).join("\n");
    }

    // shows the effective value unless the user is typing
    function syncText() {
        if (row.textual && !textBox.input.activeFocus) {
            textBox.text = String(row.value);
            textBox.lastCommitted = textBox.text;
        } else if (row.spec.type === "stringList" && !listEdit.activeFocus) {
            listEdit.text = row.listText(row.value);
        }
    }

    onValueChanged: row.syncText()
    Component.onCompleted: row.syncText()

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: Tokens.borderWidth
        color: Theme.border
    }

    Column {
        id: labels

        anchors.left: parent.left
        anchors.right: controls.left
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3

        UiText {
            width: parent.width
            text: row.spec.label
            font.pixelSize: Tokens.fontDefault
            elide: Text.ElideRight
        }

        UiText {
            width: parent.width
            visible: text.length > 0
            text: row.spec.description
            color: Theme.secondaryText
            font.pixelSize: Tokens.fontSmall
            wrapMode: Text.Wrap
        }

        UiText {
            width: parent.width
            visible: row.error.length > 0
            text: row.error
            color: Theme.error
            font.pixelSize: Tokens.fontSmall
            wrapMode: Text.Wrap
        }

        UiText {
            width: parent.width
            text: row.key
            color: Theme.mutedText
            font.pixelSize: Tokens.fontCaption
        }
    }

    Row {
        id: controls

        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        SoftButton {
            anchors.verticalCenter: parent.verticalCenter
            visible: row.overridden
            glyph: Icons.refresh
            variant: "ghost"
            onClicked: {
                row.error = Settings.reset(row.key);
                row.syncText();
            }
        }

        SoftSwitch {
            anchors.verticalCenter: parent.verticalCenter
            visible: row.spec.type === "bool"
            checked: row.value === true
            onClicked: row.apply(!row.value)
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            visible: row.spec.type === "enum"
            spacing: 4

            Repeater {
                model: row.spec.type === "enum" ? row.spec.choices : []

                SoftButton {
                    required property string modelData
                    label: modelData
                    variant: row.value === modelData ? "accent" : "tonal"
                    onClicked: row.apply(modelData)
                }
            }
        }

        TextBox {
            id: textBox
            anchors.verticalCenter: parent.verticalCenter
            visible: row.textual
            implicitWidth: row.spec.type === "string" ? 300 : 120
            invalid: row.error.length > 0
            onCommitted: function(text) { row.applyText(text); }
        }

        // one entry per line; applied when focus leaves
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: row.spec.type === "stringList"
            width: 300
            height: Math.min(listEdit.contentHeight + 16, 220)
            color: Theme.background
            border.width: Tokens.borderWidth
            border.color: row.error.length > 0 ? Theme.error : (listEdit.activeFocus ? Theme.accent : Theme.border)
            clip: true

            Flickable {
                anchors.fill: parent
                anchors.margins: 8
                contentHeight: listEdit.contentHeight
                boundsBehavior: Flickable.StopAtBounds

                TextEdit {
                    id: listEdit
                    width: parent.width
                    color: Theme.text
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.accentText
                    selectByMouse: true
                    font.family: Theme.fontFamily
                    font.weight: Theme.fontWeight
                    font.pixelSize: Tokens.fontBody
                    renderType: Text.NativeRendering

                    onActiveFocusChanged: {
                        if (activeFocus || row.spec.type !== "stringList")
                            return;
                        const items = text.split("\n").map(function(line) { return line.trim(); })
                            .filter(function(line) { return line.length > 0; });
                        if (JSON.stringify(items) !== JSON.stringify(row.value))
                            row.apply(items);
                    }
                }
            }
        }
    }
}
