import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import qs.components
import qs.config
import qs.style

Item {
    id: root

    signal wallpaperApplied(string path)

    readonly property string homeDirectory: String(Quickshell.env("HOME") || "")
    // wallpaper.directory as written ("~/…"), for messages, and expanded, for the scan
    readonly property string directorySetting: Settings.values["wallpaper.directory"]
    readonly property string wallpaperDirectory: Settings.expandPath(root.directorySetting)

    property string filterText: ""
    property int selectedIndex: 0
    property var wallpapers: []
    property bool isLoading: true
    property bool isApplying: false
    property string pendingPath: ""
    property int pendingIndex: 0
    property int pendingTotal: 0
    property string statusMessage: ""

    readonly property var filteredWallpapers: {
        const query = root.filterText.trim().toLowerCase();
        if (query.length === 0)
            return root.wallpapers;

        return root.wallpapers.filter(function(item) {
            return item.name.toLowerCase().includes(query)
                || item.path.toLowerCase().includes(query);
        });
    }

    readonly property int columns: Math.max(1, Math.floor(wallpaperGrid.width / wallpaperGrid.cellWidth))

    readonly property var selectedWallpaper: root.selectedIndex >= 0
        && root.selectedIndex < root.filteredWallpapers.length
        ? root.filteredWallpapers[root.selectedIndex]
        : null

    readonly property var scanCommand: [
        Quickshell.shellPath("scripts/wallpaper-scan"),
        root.wallpaperDirectory
    ]

    readonly property var applyCommand: [
        Quickshell.shellPath("scripts/wallpaper-apply"),
        root.pendingPath,
        String(root.transitionFps()),
        root.pendingPosition,
        String(root.pendingIndex),
        String(root.pendingTotal)
    ]
    // where the grow transition starts, a random point away from the edges
    property string pendingPosition: "0.5,0.5"

    // the transition runs at the focused monitor's refresh rate
    function transitionFps() {
        const monitor = Hyprland.focusedMonitor;
        const info = monitor ? monitor.lastIpcObject : null;
        return info && info.refreshRate ? Math.round(info.refreshRate) : 60;
    }

    function fileName(path) {
        const parts = String(path || "").split("/");
        return parts.length > 0 ? parts[parts.length - 1] : String(path || "");
    }

    function fileUrl(path) {
        return "file://" + encodeURI(String(path || ""))
            .replace(/#/g, "%23")
            .replace(/\?/g, "%3F");
    }

    function parseWallpaperList(output) {
        const paths = String(output || "").split("\u0000");
        const items = [];
        for (let i = 0; i < paths.length; i++) {
            const path = paths[i];
            if (!path || path.length === 0)
                continue;
            items.push({
                path: path,
                name: root.fileName(path),
                id: path
            });
        }
        root.wallpapers = items;
        root.selectedIndex = 0;
    }

    function moveSelection(offset) {
        const count = root.filteredWallpapers.length;
        if (count === 0)
            return;

        root.selectedIndex = Math.max(0, Math.min(count - 1, root.selectedIndex + offset));
        wallpaperGrid.positionViewAtIndex(root.selectedIndex, GridView.Contain);
    }

    function applySelected() {
        if (!root.selectedWallpaper || root.isApplying)
            return;

        root.pendingPath = root.selectedWallpaper.path;
        const fullIndex = root.wallpapers.findIndex(function(item) {
            return item.path === root.pendingPath;
        });
        root.pendingIndex = fullIndex >= 0 ? fullIndex + 1 : root.selectedIndex + 1;
        root.pendingTotal = root.wallpapers.length;
        root.pendingPosition = (0.1 + Math.random() * 0.89).toFixed(2) + "," + (0.1 + Math.random() * 0.89).toFixed(2);
        root.statusMessage = "Applying wallpaper…";
        root.isApplying = true;
        applyProcess.running = true;
    }

    function refreshWallpapers() {
        if (scanProcess.running)
            return;
        root.isLoading = true;
        root.statusMessage = "Scanning wallpapers…";
        scanProcess.running = true;
    }

    onFilterTextChanged: {
        root.selectedIndex = 0;
        root.statusMessage = "";
    }

    onFilteredWallpapersChanged: {
        if (root.filteredWallpapers.length === 0)
            root.selectedIndex = 0;
        else
            root.selectedIndex = Math.min(root.selectedIndex, root.filteredWallpapers.length - 1);
    }

    Component.onCompleted: root.refreshWallpapers()

    Process {
        id: scanProcess
        command: root.scanCommand

        stdout: StdioCollector {
            onStreamFinished: root.parseWallpaperList(this.text)
        }

        onExited: function(exitCode, exitStatus) {
            root.isLoading = false;
            if (exitCode !== 0 && root.wallpapers.length === 0)
                root.statusMessage = "Wallpaper folder not found or unavailable.";
            else if (root.wallpapers.length === 0)
                root.statusMessage = "No supported images in " + root.directorySetting + ".";
            else
                root.statusMessage = "";
        }
    }

    Process {
        id: applyProcess
        command: root.applyCommand

        stdout: StdioCollector {
            id: applyOutput
        }

        stderr: StdioCollector {
            id: applyErrors
        }

        onExited: function(exitCode, exitStatus) {
            root.isApplying = false;
            if (exitCode === 0) {
                root.statusMessage = "Wallpaper applied";
                root.wallpaperApplied(root.pendingPath);
            } else {
                const details = String(applyErrors.text || applyOutput.text || "").trim();
                root.statusMessage = details.length > 0
                    ? details.split(/\r?\n/)[0]
                    : "Could not apply wallpaper. Check the wallpaper service.";
            }
        }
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
                    text: Icons.image
                    color: Theme.accent
                    font.pixelSize: Tokens.fontTitle
                }

                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Wallpapers"
                    font.pixelSize: Tokens.fontXLarge
                }

                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.isLoading
                        ? "Scanning…"
                        : root.filteredWallpapers.length + " of " + root.wallpapers.length
                    color: Theme.secondaryText
                    font.pixelSize: Tokens.fontSmall
                }
            }

            SoftButton {
                id: refreshButton
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                label: "Refresh"
                glyph: Icons.refresh
                fontSize: Tokens.fontSmall
                enabled: !root.isLoading
                onClicked: root.refreshWallpapers()
            }
        }

        Row {
            id: body
            width: parent.width
            height: Math.max(0, parent.height - header.height - footer.height - 20)
            spacing: 16

            Item {
                id: gridPane
                width: Math.floor((body.width - body.spacing) * 0.62)
                height: body.height

                GridView {
                    id: wallpaperGrid
                    anchors.fill: parent
                    clip: true
                    cellWidth: 194
                    cellHeight: 126
                    model: root.filteredWallpapers
                    currentIndex: root.selectedIndex
                    boundsBehavior: Flickable.StopAtBounds
                    keyNavigationEnabled: false

                    delegate: Item {
                        id: wallpaperTile
                        required property var modelData
                        required property int index

                        readonly property bool isSelected: index === root.selectedIndex

                        width: wallpaperGrid.cellWidth - 10
                        height: wallpaperGrid.cellHeight - 10

                        Rectangle {
                            clip: true
                            anchors.fill: parent
                            anchors.margins: 3
                            color: Theme.surface
                            border.width: Tokens.borderWidth
                            border.color: Theme.border

                            Image {
                                id: thumbnail
                                anchors.fill: parent
                                source: root.fileUrl(wallpaperTile.modelData.path)
                                sourceSize: Qt.size(width, height)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                smooth: true
                            }

                            Icon {
                                anchors.centerIn: parent
                                visible: thumbnail.status !== Image.Ready
                                text: Icons.image
                                color: Theme.mutedText
                                font.pixelSize: Tokens.fontGlyph
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 24
                                color: Theme.tint(Theme.background, 0.85)
                            }

                            UiText {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                height: 24
                                text: wallpaperTile.modelData.name
                                font.pixelSize: Tokens.fontSmall
                                elide: Text.ElideMiddle
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            visible: wallpaperTile.isSelected
                            color: "transparent"
                            border.width: 2
                            border.color: Theme.accent
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selectedIndex = wallpaperTile.index
                            onClicked: root.selectedIndex = wallpaperTile.index
                            onDoubleClicked: {
                                root.selectedIndex = wallpaperTile.index;
                                root.applySelected();
                            }
                        }
                    }
                }

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 30
                    spacing: 6
                    visible: root.filteredWallpapers.length === 0

                    UiText {
                        width: parent.width
                        text: root.isLoading ? "Scanning wallpapers" : "No wallpapers found"
                        font.pixelSize: Tokens.fontLarge
                        horizontalAlignment: Text.AlignHCenter
                    }

                    UiText {
                        width: parent.width
                        text: root.isLoading
                            ? "Reading " + root.directorySetting
                            : (root.filterText.trim().length > 0
                                ? "Try another search term."
                                : "Add images to " + root.directorySetting + " and refresh.")
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontBody
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                    }
                }
            }

            Rectangle {
                id: previewPane
                width: Math.max(0, body.width - gridPane.width - body.spacing)
                height: body.height
                color: Theme.surface
                border.width: Tokens.borderWidth
                border.color: Theme.border

                Rectangle {
                    clip: true
                    id: previewFrame
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 10
                    height: Math.min(parent.height * 0.62, width * 0.72)
                    color: Theme.background

                    Image {
                        id: largePreview
                        anchors.fill: parent
                        source: root.selectedWallpaper
                            ? root.fileUrl(root.selectedWallpaper.path)
                            : ""
                        sourceSize: Qt.size(width, height)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        smooth: true
                    }

                    UiText {
                        anchors.centerIn: parent
                        text: root.selectedWallpaper ? "Loading preview" : "Select a wallpaper"
                        color: Theme.secondaryText
                        font.pixelSize: Tokens.fontBody
                        visible: !root.selectedWallpaper || largePreview.status !== Image.Ready
                    }
                }

                UiText {
                    id: selectedName
                    anchors.top: previewFrame.bottom
                    anchors.topMargin: 12
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    text: root.selectedWallpaper ? root.selectedWallpaper.name : "No wallpaper selected"
                    font.pixelSize: Tokens.fontMedium
                    elide: Text.ElideMiddle
                }

                UiText {
                    id: selectedPath
                    anchors.top: selectedName.bottom
                    anchors.topMargin: 3
                    anchors.left: selectedName.left
                    anchors.right: selectedName.right
                    text: root.selectedWallpaper ? root.selectedWallpaper.path : root.wallpaperDirectory
                    color: Theme.secondaryText
                    font.pixelSize: Tokens.fontCaption
                    elide: Text.ElideMiddle
                }

                SoftButton {
                    id: applyButton
                    anchors.top: selectedPath.bottom
                    anchors.topMargin: 14
                    anchors.left: selectedName.left
                    anchors.right: selectedName.right
                    implicitHeight: 40
                    label: root.isApplying ? "Applying…" : "Apply wallpaper"
                    variant: "accent"
                    accent: Theme.accent
                    enabled: Boolean(root.selectedWallpaper) && !root.isApplying
                    onClicked: root.applySelected()
                }

                UiText {
                    anchors.top: applyButton.bottom
                    anchors.topMargin: 8
                    anchors.left: selectedName.left
                    anchors.right: selectedName.right
                    text: root.statusMessage
                    color: root.statusMessage === "Wallpaper applied" ? Theme.success : Theme.secondaryText
                    font.pixelSize: Tokens.fontSmall
                    horizontalAlignment: Text.AlignHCenter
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
                text: "↑ ↓ ← → move  ·  Enter or double click to apply"
                color: Theme.mutedText
                font.pixelSize: Tokens.fontCaption
            }

            UiText {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "Esc closes"
                color: Theme.mutedText
                font.pixelSize: Tokens.fontCaption
            }
        }
    }
}
