import QtQuick
import qs.components
import qs.config
import qs.style

// One declared setting: its label and description, a control for its type, and a reset button
// while it differs from the default. Every change goes through Settings.set(), so the
// validation and the error text are the same as over IPC.
SettingCard {
    id: row

    required property string key
    readonly property var spec: Settings.schema[row.key]
    readonly property var value: Settings.values[row.key]
    readonly property bool overridden: Settings.stored[row.key] !== undefined
    readonly property bool choice: row.spec.choices.length > 0
    readonly property bool textual: !row.choice && ["int", "number", "string"].indexOf(row.spec.type) >= 0

    title: row.spec.label
    subtitle: row.spec.description
    caption: row.key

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

    RoundButton {
        anchors.verticalCenter: parent.verticalCenter
        visible: row.overridden
        glyph: Icons.refresh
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

    Segmented {
        anchors.verticalCenter: parent.verticalCenter
        visible: row.choice
        options: row.spec.choices.map(function(value) { return { key: value, label: String(value) }; })
        current: row.value
        onPicked: function(value) { row.apply(value); }
    }

    TextBox {
        id: textBox
        anchors.verticalCenter: parent.verticalCenter
        visible: row.textual
        implicitWidth: row.spec.type === "string" ? 320 : 120
        invalid: row.error.length > 0
        onCommitted: function(text) { row.applyText(text); }
    }

    // one entry per line; applied when focus leaves
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        visible: row.spec.type === "stringList"
        width: 320
        height: Math.min(listEdit.contentHeight + 20, 300)
        radius: Tokens.radiusField
        color: Theme.control
        border.width: listEdit.activeFocus || row.error.length > 0 ? 2 : 0
        border.color: row.error.length > 0 ? Theme.text : Theme.accent

        Flickable {
            anchors.fill: parent
            anchors.margins: 10
            contentHeight: listEdit.contentHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            TextEdit {
                id: listEdit
                width: parent.width
                color: Theme.text
                selectionColor: Theme.accent
                selectedTextColor: Theme.accentText
                selectByMouse: true
                font.family: Theme.fontFamily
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
