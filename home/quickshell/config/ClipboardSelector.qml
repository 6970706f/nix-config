import Quickshell
import Quickshell.Io
import QtQuick

// Clipboard history kept by cliphist. Anything copied is untrusted, so it is only ever
// shown as plain text, and decoded images live in the private runtime directory.
Item {
    id: root

    signal copied()

    // Read by the launcher's key handling, which moves by whole rows of a selector.
    readonly property int columns: 1
    readonly property int previewLimit: 20000
    readonly property string previewDirectory: String(Quickshell.env("XDG_RUNTIME_DIR") || "")
        + "/quickshell-clipboard"

    property string filterText: ""
    property int selectedIndex: 0
    property var entries: []
    property bool isLoading: true
    property string statusMessage: ""

    property var previewEntry: null
    property string previewText: ""
    property string previewImage: ""
    property bool previewTruncated: false

    property string copyId: ""
    property string deleteLine: ""

    readonly property var filteredEntries: {
        const query = root.filterText.trim().toLowerCase();
        if (query.length === 0)
            return root.entries;

        return root.entries.filter(function(item) {
            return item.label.toLowerCase().includes(query);
        });
    }

    readonly property var selectedEntry: root.selectedIndex >= 0
        && root.selectedIndex < root.filteredEntries.length
        ? root.filteredEntries[root.selectedIndex]
        : null

    function imagePath(entry) {
        return root.previewDirectory + "/" + entry.id + "." + entry.format;
    }

    // Lines look like "<id>\t<preview>", where binary previews read
    // "[[ binary data 279 KiB png 1897x800 ]]".
    function parseHistory(output) {
        const items = [];
        const lines = String(output || "").split("\n");
        for (let i = 0; i < lines.length; i++) {
            const tab = lines[i].indexOf("\t");
            if (tab <= 0 || !/^\d+$/.test(lines[i].slice(0, tab)))
                continue;

            const preview = lines[i].slice(tab + 1);
            const binary = preview.match(/^\[\[ binary data (\S+ \S+) (\S+)(?: (\d+x\d+))? \]\]$/);
            const format = binary ? binary[2].toLowerCase() : "";
            items.push({
                id: lines[i].slice(0, tab),
                line: lines[i],
                format: format,
                isBinary: !!binary,
                isImage: ["png", "jpeg", "jpg", "webp", "gif", "bmp"].indexOf(format) >= 0,
                label: binary
                    ? [format.toUpperCase(), binary[3], binary[1]].filter(Boolean).join(" · ")
                    : preview
            });
        }
        root.entries = items;
    }

    function moveSelection(offset) {
        const count = root.filteredEntries.length;
        if (count === 0)
            return;

        root.selectedIndex = Math.max(0, Math.min(count - 1, root.selectedIndex + offset));
        historyList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
    }

    function refreshHistory() {
        if (listProcess.running)
            return;
        root.isLoading = true;
        root.statusMessage = "";
        listProcess.running = true;
    }

    function clearPreview() {
        root.previewText = "";
        root.previewImage = "";
        root.previewTruncated = false;
    }

    function loadPreview() {
        const entry = root.selectedEntry;
        if (!entry || (entry.isBinary && !entry.isImage)) {
            root.clearPreview();
            return;
        }
        // Whatever is selected when the running decode ends gets loaded next.
        if (previewProcess.running)
            return;
        root.previewEntry = entry;
        previewProcess.running = true;
    }

    function copyEntry(entry) {
        if (!entry || copyProcess.running)
            return;
        root.statusMessage = "";
        root.copyId = entry.id;
        copyProcess.running = true;
    }

    // Named for the launcher, which confirms every selector with Enter.
    function applySelected() {
        root.copyEntry(root.selectedEntry);
    }

    function deleteEntry(entry) {
        if (!entry || deleteProcess.running)
            return;
        root.statusMessage = "";
        root.deleteLine = entry.line;
        deleteProcess.running = true;
    }

    function deleteSelected() {
        root.deleteEntry(root.selectedEntry);
    }

    onFilterTextChanged: root.selectedIndex = 0

    onFilteredEntriesChanged: {
        if (root.filteredEntries.length === 0)
            root.selectedIndex = 0;
        else
            root.selectedIndex = Math.min(root.selectedIndex, root.filteredEntries.length - 1);
    }

    onSelectedEntryChanged: previewDelay.restart()

    Component.onCompleted: root.refreshHistory()
    Component.onDestruction: Quickshell.execDetached(["rm", "-rf", root.previewDirectory])

    // Holding an arrow key should not decode every row it passes.
    Timer {
        id: previewDelay
        interval: 80
        onTriggered: root.loadPreview()
    }

    Process {
        id: listProcess
        command: ["cliphist", "list"]

        stdout: StdioCollector {
            onStreamFinished: root.parseHistory(this.text)
        }

        onExited: function(exitCode, exitStatus) {
            root.isLoading = false;
            if (exitCode !== 0)
                root.statusMessage = "Could not read the history. Check that cliphist is installed.";
        }
    }

    Process {
        id: previewProcess
        command: {
            const entry = root.previewEntry;
            if (!entry)
                return [];
            if (entry.isImage)
                return [
                    "bash", "-c",
                    'umask 077\nmkdir -p "$2" && cliphist decode "$1" > "$3"',
                    "ClipboardPreview", entry.id, root.previewDirectory, root.imagePath(entry)
                ];
            return [
                "bash", "-c",
                'cliphist decode "$1" | head -c "$2"',
                "ClipboardPreview", entry.id, String(root.previewLimit + 1)
            ];
        }

        stdout: StdioCollector {
            id: previewOutput
        }

        onExited: function(exitCode, exitStatus) {
            const entry = root.previewEntry;
            root.clearPreview();
            if (exitCode === 0 && entry.isImage) {
                root.previewImage = "file://" + encodeURI(root.imagePath(entry));
            } else if (exitCode === 0) {
                root.previewTruncated = previewOutput.text.length > root.previewLimit;
                root.previewText = previewOutput.text.slice(0, root.previewLimit);
            }
            if (root.selectedEntry && root.selectedEntry.id !== entry.id)
                root.loadPreview();
        }
    }

    Process {
        id: copyProcess
        command: [
            "bash", "-c",
            // wl-copy stays behind to serve the clipboard, so it must not hold these pipes open.
            'set -o pipefail\ncliphist decode "$1" | wl-copy >/dev/null 2>&1',
            "ClipboardCopy", root.copyId
        ]

        onExited: function(exitCode, exitStatus) {
            if (exitCode === 0)
                root.copied();
            else
                root.statusMessage = "Could not copy this item. Check that wl-copy is installed.";
        }
    }

    Process {
        id: deleteProcess
        command: [
            "bash", "-c",
            'printf "%s\\n" "$1" | cliphist delete',
            "ClipboardDelete", root.deleteLine
        ]

        onExited: function(exitCode, exitStatus) {
            if (exitCode === 0) {
                root.entries = root.entries.filter(function(item) {
                    return item.line !== root.deleteLine;
                });
            } else {
                root.statusMessage = "Could not remove this item.";
            }
        }
    }

    ScriptModel {
        id: historyModel
        objectProp: "id"
        values: root.filteredEntries
    }

    Column {
        anchors.fill: parent
        spacing: 10

        Item {
            id: header
            width: parent.width
            height: 32

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Theme.icons.clipboard
                    color: Theme.iris
                    font.pixelSize: 18
                }

                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Clipboard"
                    font.pixelSize: 16
                }

                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.isLoading
                        ? "Reading…"
                        : root.filteredEntries.length + " of " + root.entries.length
                    color: Theme.subtle
                    font.pixelSize: 11
                }
            }

            SoftButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                label: "Refresh"
                glyph: Theme.icons.refresh
                fontSize: 11
                enabled: !root.isLoading
                onClicked: root.refreshHistory()
            }
        }

        Row {
            id: body
            width: parent.width
            height: Math.max(0, parent.height - header.height - footer.height - 20)
            spacing: 16

            Item {
                id: listPane
                width: Math.floor((body.width - body.spacing) * 0.55)
                height: body.height

                ListView {
                    id: historyList
                    anchors.fill: parent
                    clip: true
                    spacing: 2
                    model: historyModel
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Rectangle {
                        id: historyRow

                        required property var modelData
                        required property int index

                        readonly property bool isSelected: index === root.selectedIndex

                        width: historyList.width
                        height: 34
                        color: isSelected ? Theme.tint(Theme.iris, 0.16) : "transparent"

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton
                            onPositionChanged: root.selectedIndex = historyRow.index
                            onClicked: root.copyEntry(historyRow.modelData)
                        }

                        Icon {
                            id: historyIcon
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16
                            text: historyRow.modelData.isImage ? Theme.icons.image : Theme.icons.clipboard
                            color: historyRow.isSelected ? Theme.iris : Theme.muted
                            font.pixelSize: 13
                        }

                        UiText {
                            anchors.left: historyIcon.right
                            anchors.leftMargin: 8
                            anchors.right: historyRow.isSelected ? removeButton.left : parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: historyRow.modelData.label
                            textFormat: Text.PlainText
                            color: historyRow.modelData.isBinary ? Theme.subtle : Theme.text
                            font.pixelSize: 12
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }

                        SoftButton {
                            id: removeButton
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            implicitHeight: 34
                            visible: historyRow.isSelected
                            variant: "ghost"
                            glyph: Theme.icons.trash
                            onClicked: root.deleteEntry(historyRow.modelData)
                        }
                    }
                }

                UiText {
                    anchors.centerIn: parent
                    width: parent.width - 30
                    visible: root.filteredEntries.length === 0
                    text: {
                        if (root.isLoading)
                            return "Reading the history";
                        if (root.statusMessage.length > 0)
                            return root.statusMessage;
                        return root.filterText.trim().length > 0
                            ? "Nothing matches this search."
                            : "Nothing has been copied yet.";
                    }
                    color: Theme.subtle
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }
            }

            Rectangle {
                id: previewPane
                width: Math.max(0, body.width - listPane.width - body.spacing)
                height: body.height
                color: Theme.surface

                Item {
                    id: previewArea
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: previewDetails.top
                    anchors.margins: 12

                    Image {
                        id: imagePreview
                        anchors.fill: parent
                        visible: root.previewImage.length > 0
                        source: root.previewImage
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        sourceSize.width: 800
                        horizontalAlignment: Image.AlignHCenter
                        verticalAlignment: Image.AlignTop
                    }

                    Flickable {
                        anchors.fill: parent
                        visible: root.previewText.length > 0
                        clip: true
                        contentHeight: textPreview.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds

                        UiText {
                            id: textPreview
                            width: parent.width
                            text: root.previewText
                            textFormat: Text.PlainText
                            font.pixelSize: 12
                            wrapMode: Text.WrapAnywhere
                            verticalAlignment: Text.AlignTop
                        }
                    }
                }

                UiText {
                    id: previewDetails
                    anchors.left: copyButton.left
                    anchors.right: copyButton.right
                    anchors.bottom: copyButton.top
                    anchors.bottomMargin: 10
                    text: {
                        if (!root.selectedEntry)
                            return "Nothing selected";
                        if (root.selectedEntry.isBinary)
                            return root.selectedEntry.label;
                        return root.previewTruncated
                            ? "Text · first " + root.previewLimit + " characters shown"
                            : "Text · " + root.previewText.length + " characters";
                    }
                    color: Theme.subtle
                    font.pixelSize: 10
                    elide: Text.ElideRight
                }

                SoftButton {
                    id: copyButton
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: statusLabel.top
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    anchors.bottomMargin: statusLabel.text.length > 0 ? 8 : 0
                    implicitHeight: 36
                    label: "Copy"
                    variant: "accent"
                    enabled: !!root.selectedEntry
                    onClicked: root.applySelected()
                }

                UiText {
                    id: statusLabel
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 12
                    text: root.entries.length > 0 ? root.statusMessage : ""
                    color: Theme.love
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }
        }

        Item {
            id: footer
            width: parent.width
            height: 16

            UiText {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "↑ ↓ move  ·  Enter or click to copy  ·  Del removes"
                color: Theme.muted
                font.pixelSize: 10
            }

            UiText {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "Esc closes"
                color: Theme.muted
                font.pixelSize: 10
            }
        }
    }
}
