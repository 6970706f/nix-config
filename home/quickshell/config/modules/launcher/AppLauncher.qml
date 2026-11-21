import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import qs.components
import qs.config
import qs.modules.bar
import qs.style
import "ApplicationSearch.js" as ApplicationSearch
import "CommandParser.js" as CommandParser

// Composition and flow of the launcher: a rofi-style input and list, query modes and launching.
// Ranking lives in ApplicationSearch.js, command parsing in CommandParser.js,
// launch history in LauncherState and the file index in FileSearchService.
// A transparent overlay over the bar's screen holds the panel in the middle; clicking outside closes it.
PanelWindow {
    id: root

    property var anchorWindow: null

    screen: root.anchorWindow ? root.anchorWindow.screen : null
    visible: false
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:launcher"
    WlrLayershell.keyboardFocus: root.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property int listWidth: 640
    readonly property int rowHeight: 38
    readonly property int visibleRows: 10
    readonly property int searchHeight: 40
    readonly property int contentGap: 10
    readonly property int padding: 16
    // wall and clip selectors are grids with a preview, so they get a larger panel
    readonly property int selectorWidth: 1080
    readonly property int selectorHeight: 740
    readonly property int outerMargin: 12

    property string searchQuery: ""
    property int selectedIndex: 0
    readonly property var selectedDirectory: {
        if (root.selectorMode)
            return null;
        const item = root.results[root.selectedIndex];
        return item && item.type === "directory" ? item : null;
    }
    property string launchError: ""
    property bool commandConfirmationRequired: false
    property var pendingCommandArgs: []
    property string pendingCommandText: ""

    property string searchEngineTemplate: "https://www.google.com/search?q=%s"
    readonly property string homeDirectory: String(Quickshell.env("HOME") || "")
    readonly property var fileSearchDirectories: root.homeDirectory.length > 0 ? [
        root.homeDirectory + "/Documents",
        root.homeDirectory + "/Downloads",
        root.homeDirectory + "/Projects",
        root.homeDirectory + "/Desktop",
        root.homeDirectory + "/Code",
        root.homeDirectory + "/Development",
        root.homeDirectory + "/dev",
        root.homeDirectory + "/src",
        root.homeDirectory + "/Work",
        root.homeDirectory + "/Pictures",
        root.homeDirectory + "/Videos",
        root.homeDirectory + "/Music",
        root.homeDirectory + "/Public",
        root.homeDirectory + "/Templates",
        "/etc/nixos"
    ] : []

    readonly property var allApplications: {
        return [...DesktopEntries.applications.values]
            .filter(function(entry) {
                return entry && !entry.noDisplay && (entry.name || entry.id);
            })
            .sort(function(first, second) {
                return String(first.name || first.id).localeCompare(
                    String(second.name || second.id)
                );
            });
    }

    readonly property var usageSortedApplications:
        ApplicationSearch.sortByUsage(root.allApplications, launcherState.launchCounts)

    readonly property var filteredApplications: ApplicationSearch.filterApplications(
        root.allApplications,
        root.usageSortedApplications,
        root.searchQuery.trim().toLowerCase()
    )

    // what the list shows: every app by usage with an empty query, otherwise the query's results
    readonly property var results: {
        const rawQuery = root.searchQuery.trim();
        if (rawQuery.length === 0)
            return root.usageSortedApplications.map(ApplicationSearch.applicationResult);

        const mode = root.queryMode;
        if (mode === "resolution")
            return root.resolutionResults;
        if (mode === "command") {
            const parsed = CommandParser.parseCommandLine(rawQuery.slice(1).trim());
            return [{
                type: "command",
                id: "command:current",
                name: parsed.valid ? parsed.args.join(" ") : "Run command in Kitty",
                icon: "utilities-terminal",
                details: parsed.valid
                    ? (CommandParser.commandRunsDirectly(parsed.args) ? "System action" : "Runs in Kitty")
                    : (rawQuery.slice(1).trim().length === 0
                        ? "Type a command after >"
                        : parsed.error),
                commandArgs: parsed.valid ? parsed.args : [],
                valid: parsed.valid
            }];
        }
        if (mode === "web") {
            const terms = rawQuery.slice(1).trim();
            if (terms.length === 0)
                return [];
            return [{
                type: "web",
                id: "web:" + terms,
                name: terms,
                icon: "web-browser",
                details: "Web search",
                url: root.buildSearchUrl(terms)
            }];
        }
        if (mode === "github") {
            const terms = rawQuery.replace(/^github\s+/i, "").trim();
            return [{
                type: "web",
                id: "github:" + terms,
                name: terms,
                icon: "github",
                details: "GitHub search",
                url: "https://github.com/search?q=" + encodeURIComponent(terms)
            }];
        }
        if (mode === "calculator") {
            const value = Calculator.tryCalculate(rawQuery);
            if (value === null)
                return [];
            return [{
                type: "calculator",
                id: "calculator:" + rawQuery,
                name: Calculator.formatNumber(value),
                icon: "accessories-calculator",
                details: "Enter copies the result",
                result: Calculator.formatNumber(value)
            }];
        }

        return ApplicationSearch.rankResults(
            root.filteredApplications,
            fileSearch.entries,
            rawQuery.toLowerCase(),
            {
                history: launcherState.usageHistory,
                homeDirectory: root.homeDirectory,
                now: Date.now()
            }
        );
    }

    readonly property string queryMode: {
        const query = root.searchQuery.trim();
        if (/^res(?:\s|$)/i.test(query))
            return "resolution";
        if (query.startsWith(">"))
            return "command";
        if (query.startsWith("?"))
            return "web";
        if (/^github\s+/i.test(query))
            return "github";
        return Calculator.tryCalculate(query) !== null ? "calculator" : "search";
    }

    readonly property var resolutionResults: {
        const monitor = Hyprland.focusedMonitor;
        const info = monitor ? monitor.lastIpcObject : null;
        if (!info || !info.name || !info.availableModes)
            return [];

        const current = info.width + "x" + info.height + "@" + Math.round(info.refreshRate);
        const modes = ({});
        const addMode = function(width, height, refresh) {
            const key = width + "x" + height + "@" + Math.round(refresh);
            if (!modes[key] || refresh > modes[key].refresh)
                modes[key] = { key: key, width: width, height: height, refresh: refresh };
        };
        addMode(info.width, info.height, info.refreshRate);
        for (let i = 0; i < info.availableModes.length; i++) {
            const match = String(info.availableModes[i]).match(/^(\d+)x(\d+)@([\d.]+)Hz$/);
            if (match)
                addMode(Number(match[1]), Number(match[2]), Number(match[3]));
        }

        const results = Object.values(modes).sort(function(first, second) {
            return second.width * second.height - first.width * first.height
                || second.refresh - first.refresh;
        }).map(function(mode) {
            const label = mode.width + "x" + mode.height + " · " + Math.round(mode.refresh) + " Hz";
            return {
                type: "resolution",
                id: "resolution:" + mode.key,
                name: label,
                icon: "video-display",
                details: info.name + (mode.key === current ? " · Current" : ""),
                commandArgs: [info.name, mode.width + "x" + mode.height + "@" + mode.refresh.toFixed(2), String(info.scale)]
            };
        });
        results.unshift({
            type: "resolution",
            id: "resolution:default",
            name: "Default resolution",
            icon: "video-display",
            details: "All monitors",
            commandArgs: []
        });

        const terms = root.searchQuery.trim().replace(/^res\s*/i, "").toLowerCase().split(/\s+/);
        return results.filter(function(item) {
            return terms.every(function(term) { return item.name.toLowerCase().includes(term); });
        });
    }

    onQueryModeChanged: {
        if (root.queryMode === "resolution")
            Hyprland.refreshMonitors();
    }

    readonly property bool wallpaperMode: /^wall(?:\s|$)/i.test(root.searchQuery.trim())
    readonly property string wallpaperFilterText: root.searchQuery.trim().replace(/^wall\s*/i, "").trim()

    readonly property bool clipboardMode: /^clip(?:\s|$)/i.test(root.searchQuery.trim())
    readonly property string clipboardFilterText: root.searchQuery.trim().replace(/^clip\s*/i, "").trim()

    readonly property bool selectorMode: root.wallpaperMode || root.clipboardMode
    readonly property var activeSelector: root.wallpaperMode
        ? wallpaperSelectorLoader.item
        : (root.clipboardMode ? clipboardSelectorLoader.item : null)

    function executeCommand() {
        const parsed = CommandParser.parseCommandLine(root.searchQuery.trim().slice(1).trim());
        if (!parsed.valid) {
            root.launchError = parsed.error;
            return;
        }
        root.pendingCommandArgs = parsed.args;
        root.pendingCommandText = parsed.args.join(" ");
        if (CommandParser.commandNeedsConfirmation(parsed.args)) {
            root.commandConfirmationRequired = true;
            return;
        }
        root.executePendingCommand();
    }

    function executePendingCommand() {
        if (!root.pendingCommandArgs || root.pendingCommandArgs.length === 0)
            return;
        try {
            const command = CommandParser.commandRunsDirectly(root.pendingCommandArgs)
                ? root.pendingCommandArgs
                : [Host.apps.terminal, "--hold", "-e"].concat(root.pendingCommandArgs);
            Quickshell.execDetached({
                command: command,
                workingDirectory: root.homeDirectory
            });
            if (!CommandParser.commandRunsDirectly(root.pendingCommandArgs)) {
                Quickshell.execDetached({
                    command: [Quickshell.shellPath("scripts/center-terminal")]
                });
            }
            root.commandConfirmationRequired = false;
            root.closePanel();
        } catch (error) {
            console.error("AppLauncher: command launch failed:", error);
            root.launchError = "Unable to launch this command or action. Check the Quickshell log.";
        }
    }

    function buildSearchUrl(terms) {
        const encoded = encodeURIComponent(String(terms || "").trim());
        const template = root.searchEngineTemplate || "https://www.google.com/search?q=%s";
        return template.indexOf("%s") >= 0
            ? template.replace("%s", encoded)
            : template + encoded;
    }

    function openExternal(url) {
        if (!url)
            return;
        try {
            Quickshell.execDetached({ command: ["xdg-open", String(url)] });
            root.closePanel();
        } catch (error) {
            console.error("AppLauncher: unable to open URL:", error);
            root.launchError = "Unable to open the default browser. Check that xdg-utils is installed.";
        }
    }

    function launchApplication(entry) {
        if (!entry) {
            root.launchError = "Select an application first.";
            return;
        }
        const command = entry.command;
        if (!command || command.length === 0) {
            root.launchError = "No launch command is available for this application.";
            console.warn("AppLauncher: no parsed command for", entry.name || entry.id);
            return;
        }
        try {
            Quickshell.execDetached({
                command: command,
                workingDirectory: entry.workingDirectory
            });
            launcherState.recordHistory("app", entry);
            root.closePanel();
        } catch (error) {
            console.error("AppLauncher: launch failed:", entry.name || entry.id, error);
            root.launchError = "Unable to launch " + (entry.name || "this application") + ". Check qs log.";
        }
    }

    function copyCalculationResult(item) {
        if (!item || item.type !== "calculator" || !item.result)
            return;
        Quickshell.clipboardText = String(item.result);
        root.closePanel();
    }

    // "code" -> "Code", for the directory opener chips
    function appLabel(command) {
        return command.charAt(0).toUpperCase() + command.slice(1);
    }

    function openDirectory(item, command) {
        try {
            Quickshell.execDetached({ command: [command, String(item.path)] });
            launcherState.recordHistory("directory", item);
            root.closePanel();
        } catch (error) {
            console.error("AppLauncher: unable to open folder:", error);
            root.launchError = "Unable to open this folder with " + command + ".";
        }
    }

    function launchResult(item) {
        if (!item)
            return;
        if (item.type === "app") {
            root.launchApplication(item.entry);
        } else if (item.type === "directory") {
            root.openDirectory(item, Host.apps.editor);
        } else if (item.type === "file") {
            try {
                Quickshell.execDetached({ command: ["xdg-open", String(item.path)] });
                launcherState.recordHistory("file", item);
                root.closePanel();
            } catch (error) {
                console.error("AppLauncher: unable to open file:", error);
                root.launchError = "Unable to open this item. Check that xdg-utils is installed.";
            }
        } else if (item.type === "calculator") {
            root.copyCalculationResult(item);
        } else if (item.type === "web") {
            root.openExternal(item.url);
        } else if (item.type === "resolution") {
            try {
                Quickshell.execDetached({
                    command: [Quickshell.shellPath("scripts/monitor-mode")].concat(item.commandArgs)
                });
                root.closePanel();
            } catch (error) {
                console.error("AppLauncher: unable to change resolution:", error);
                root.launchError = "Unable to change the resolution. Check the Quickshell log.";
            }
        } else if (item.type === "command") {
            if (item.valid)
                root.executeCommand();
            else
                root.launchError = item.details;
        }
    }

    function moveSelection(direction) {
        const count = root.results.length;
        if (count === 0) {
            root.selectedIndex = 0;
            return;
        }
        root.selectedIndex = Math.max(0, Math.min(count - 1, root.selectedIndex + direction));
        resultsList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
    }

    readonly property int panelWidth: Math.max(320, Math.min(
        root.selectorMode ? root.selectorWidth : root.listWidth,
        root.width - root.outerMargin * 2
    ))
    readonly property int panelHeight: Math.max(240, Math.min(
        root.selectorMode
            ? root.selectorHeight
            : root.padding * 2 + root.searchHeight + root.contentGap + root.visibleRows * root.rowHeight,
        root.height - root.outerMargin * 2
    ))

    function openPanel() {
        if (root.visible) {
            Qt.callLater(function() { searchInput.forceActiveFocus(); });
            return;
        }

        root.launchError = "";
        root.selectedIndex = 0;
        searchInput.text = "";
        root.searchQuery = "";
        root.visible = true;
        fileSearch.start();

        Qt.callLater(function() {
            if (!root.visible)
                return;
            searchInput.forceActiveFocus();
            searchInput.cursorPosition = searchInput.text.length;
        });
    }

    // opens with a query already typed (IPC: appLauncher open "clip", ">", "?" …)
    function openWithQuery(query) {
        root.openPanel();
        searchInput.text = query;
        searchInput.cursorPosition = searchInput.text.length;
    }

    function closePanel() {
        if (!root.visible)
            return;

        root.visible = false;
        searchInput.text = "";
        root.searchQuery = "";
        root.selectedIndex = 0;
        root.launchError = "";
        root.commandConfirmationRequired = false;
    }

    function togglePanel() {
        if (root.visible)
            root.closePanel();
        else
            root.openPanel();
    }

    onVisibleChanged: {
        BarPopups.track(root);
        if (root.visible) {
            Qt.callLater(function() {
                if (root.visible) {
                    searchInput.forceActiveFocus();
                    searchInput.cursorPosition = searchInput.text.length;
                    resultsList.positionViewAtBeginning();
                }
            });
        } else {
            searchInput.text = "";
            root.searchQuery = "";
            root.selectedIndex = 0;
            root.launchError = "";
            root.commandConfirmationRequired = false;
        }
    }

    onSearchQueryChanged: {
        root.selectedIndex = 0;
        root.launchError = "";
        resultsList.positionViewAtBeginning();
    }

    onWallpaperFilterTextChanged: {
        if (wallpaperSelectorLoader.item)
            wallpaperSelectorLoader.item.filterText = root.wallpaperFilterText;
    }

    onClipboardFilterTextChanged: {
        if (clipboardSelectorLoader.item)
            clipboardSelectorLoader.item.filterText = root.clipboardFilterText;
    }

    onResultsChanged: {
        if (root.results.length === 0)
            root.selectedIndex = 0;
        else
            root.selectedIndex = Math.min(root.selectedIndex, root.results.length - 1);
    }

    ScriptModel {
        id: resultsModel
        objectProp: "id"
        values: root.results
    }

    LauncherState {
        id: launcherState
        homeDirectory: root.homeDirectory
    }

    FileSearchService {
        id: fileSearch
        directories: root.fileSearchDirectories
        homeDirectory: root.homeDirectory
    }

    Shortcut {
        id: dismissShortcut
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: root.visible
        onActivated: root.closePanel()
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: root.closePanel()
    }

    Item {
        id: panel
        anchors.centerIn: parent
        width: root.panelWidth
        height: root.panelHeight

        // swallows clicks on the panel's own padding so they don't reach the close area
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }

        PanelSurface {
            id: outerSurface
            window: root
            accent: Theme.accent
            padding: root.padding

            Rectangle {
                id: searchBar
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: root.searchHeight
                color: Theme.surface
                border.width: Tokens.borderWidth
                border.color: searchInput.activeFocus ? Theme.accent : Theme.border

                Item {
                    id: searchIcon
                    anchors.left: parent.left
                    anchors.leftMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    height: 32

                    Icon {
                        anchors.centerIn: parent
                        text: root.queryMode === "command"
                            ? ">"
                            : (root.queryMode === "web" ? "?" : Icons.search)
                        color: Theme.accent
                        font.pixelSize: Tokens.fontXLarge
                    }
                }

                TextInput {
                    id: searchInput
                    anchors.left: searchIcon.right
                    anchors.leftMargin: 8
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    color: Theme.text
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.accentText
                    font.family: Theme.fontFamily
                    font.weight: Theme.fontWeight
                    font.pixelSize: Tokens.fontLarge
                    verticalAlignment: TextInput.AlignVCenter
                    focus: root.visible
                    activeFocusOnTab: true
                    selectByMouse: true
                    clip: true

                    onTextChanged: {
                        if (root.commandConfirmationRequired) {
                            root.commandConfirmationRequired = false;
                            root.pendingCommandArgs = [];
                            root.pendingCommandText = "";
                        }
                        root.searchQuery = text;
                    }

                    Keys.onPressed: function(event) {
                        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                        const isEnter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                        const isDown = event.key === Qt.Key_Down || event.key === Qt.Key_Tab
                            || (ctrl && (event.key === Qt.Key_N || event.key === Qt.Key_J));
                        const isUp = event.key === Qt.Key_Up || event.key === Qt.Key_Backtab
                            || (ctrl && (event.key === Qt.Key_P || event.key === Qt.Key_K));

                        if (root.commandConfirmationRequired && isEnter) {
                            root.executePendingCommand();
                            event.accepted = true;
                        } else if (root.clipboardMode && event.key === Qt.Key_Delete) {
                            if (clipboardSelectorLoader.item)
                                clipboardSelectorLoader.item.deleteSelected();
                            event.accepted = true;
                        } else if ((event.modifiers & Qt.ShiftModifier) && isEnter && root.selectedDirectory) {
                            root.openDirectory(root.selectedDirectory, Host.apps.fileManager);
                            event.accepted = true;
                        } else if (isEnter) {
                            if (root.selectorMode && root.activeSelector)
                                root.activeSelector.applySelected();
                            else
                                root.launchResult(root.results[root.selectedIndex]);
                            event.accepted = true;
                        } else if (isDown) {
                            if (root.selectorMode && root.activeSelector)
                                root.activeSelector.moveSelection(root.activeSelector.columns);
                            else
                                root.moveSelection(1);
                            event.accepted = true;
                        } else if (isUp) {
                            if (root.selectorMode && root.activeSelector)
                                root.activeSelector.moveSelection(-root.activeSelector.columns);
                            else
                                root.moveSelection(-1);
                            event.accepted = true;
                        } else if (!root.selectorMode && event.key === Qt.Key_PageDown) {
                            root.moveSelection(root.visibleRows);
                            event.accepted = true;
                        } else if (!root.selectorMode && event.key === Qt.Key_PageUp) {
                            root.moveSelection(-root.visibleRows);
                            event.accepted = true;
                        } else if (root.wallpaperMode && event.key === Qt.Key_Right) {
                            if (wallpaperSelectorLoader.item)
                                wallpaperSelectorLoader.item.moveSelection(1);
                            event.accepted = true;
                        } else if (root.wallpaperMode && event.key === Qt.Key_Left) {
                            if (wallpaperSelectorLoader.item)
                                wallpaperSelectorLoader.item.moveSelection(-1);
                            event.accepted = true;
                        }
                    }
                }

                MouseArea {
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    z: 10
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 40
                    acceptedButtons: Qt.LeftButton
                    preventStealing: true
                    onClicked: searchInput.forceActiveFocus()
                }
            }

            Item {
                id: mainContent
                anchors.top: searchBar.bottom
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.topMargin: root.contentGap
                clip: true

                ListView {
                    id: resultsList
                    anchors.fill: parent
                    visible: !root.selectorMode && root.launchError.length === 0
                    clip: true
                    model: resultsModel
                    currentIndex: root.selectedIndex
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Item {
                        id: resultRow
                        required property var modelData
                        required property int index

                        readonly property bool isSelected: index === root.selectedIndex
                        readonly property bool isApp: modelData.type === "app"
                        readonly property real textRight: width
                            - (directoryOpeners.visible ? directoryOpeners.width + 28 : 14)

                        width: resultsList.width
                        height: root.rowHeight

                        Rectangle {
                            anchors.fill: parent
                            color: resultRow.isSelected
                                ? Theme.selected
                                : (resultMouse.containsMouse ? Theme.hover : "transparent")
                        }

                        Rectangle {
                            width: 2
                            height: parent.height
                            color: Theme.accent
                            visible: resultRow.isSelected
                        }

                        IconImage {
                            id: resultIcon
                            width: 22
                            height: 22
                            anchors.left: parent.left
                            anchors.leftMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            visible: resultRow.isApp
                            source: resultRow.isApp
                                ? Quickshell.iconPath(
                                    resultRow.modelData.icon || "application-x-executable",
                                    "application-x-executable"
                                )
                                : ""
                            asynchronous: true
                        }

                        // LauncherIcon draws on a 30px canvas
                        LauncherIcon {
                            width: 30
                            height: 30
                            scale: resultIcon.width / 30
                            anchors.centerIn: resultIcon
                            visible: !resultRow.isApp
                            item: resultRow.modelData
                        }

                        UiText {
                            id: resultName
                            anchors.left: resultIcon.right
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(
                                implicitWidth,
                                (resultRow.textRight - x) * (resultDetails.visible ? 0.6 : 1)
                            )
                            text: resultRow.modelData.name || resultRow.modelData.id || ""
                            color: resultRow.isSelected ? Theme.text : Theme.secondaryText
                            font.pixelSize: Tokens.fontMedium
                            elide: Text.ElideRight
                        }

                        UiText {
                            id: resultDetails
                            anchors.left: resultName.right
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, resultRow.textRight - x)
                            visible: !resultRow.isApp && text.length > 0
                            text: resultRow.modelData.details || ""
                            color: Theme.mutedText
                            font.pixelSize: Tokens.fontBody
                            elide: Text.ElideMiddle
                        }

                        Row {
                            id: directoryOpeners
                            z: 11
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            visible: resultRow.isSelected && resultRow.modelData.type === "directory"
                            spacing: 6

                            Repeater {
                                model: [
                                    { label: root.appLabel(Host.apps.editor), hint: "Enter", command: Host.apps.editor },
                                    { label: root.appLabel(Host.apps.fileManager), hint: "Shift Enter", command: Host.apps.fileManager }
                                ]

                                delegate: Rectangle {
                                    id: openerChip
                                    required property var modelData
                                    width: openerContent.implicitWidth + 16
                                    height: 24
                                    color: openerMouse.containsMouse ? Theme.hover : Theme.surface
                                    border.width: Tokens.borderWidth
                                    border.color: Theme.border

                                    Row {
                                        id: openerContent
                                        anchors.centerIn: parent
                                        spacing: 6

                                        UiText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: openerChip.modelData.label
                                            font.pixelSize: Tokens.fontSmall
                                        }

                                        UiText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: openerChip.modelData.hint
                                            color: Theme.mutedText
                                            font.pixelSize: Tokens.fontCaption
                                        }
                                    }

                                    MouseArea {
                                        id: openerMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.openDirectory(resultRow.modelData, openerChip.modelData.command)
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: resultMouse
                            z: 10
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton
                            preventStealing: true
                            // only real pointer movement selects, so scrolling under a resting cursor doesn't
                            onPositionChanged: root.selectedIndex = resultRow.index
                            onClicked: {
                                root.selectedIndex = resultRow.index;
                                root.launchResult(resultRow.modelData);
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.right: resultsList.right
                    y: resultsList.visibleArea.yPosition * resultsList.height
                    width: 2
                    height: Math.max(16, resultsList.visibleArea.heightRatio * resultsList.height)
                    color: Theme.mutedText
                    visible: resultsList.visible && resultsList.visibleArea.heightRatio < 1
                }

                Loader {
                    id: wallpaperSelectorLoader
                    anchors.fill: parent
                    z: 30
                    active: root.wallpaperMode
                    visible: active
                    source: "WallpaperSelector.qml"

                    onLoaded: {
                        if (item)
                            item.filterText = root.wallpaperFilterText;
                    }
                }

                Loader {
                    id: clipboardSelectorLoader
                    anchors.fill: parent
                    z: 30
                    active: root.clipboardMode
                    visible: active
                    source: "ClipboardSelector.qml"

                    onLoaded: {
                        if (item)
                            item.filterText = root.clipboardFilterText;
                    }
                }

                Connections {
                    target: clipboardSelectorLoader.item
                    function onCopied() {
                        root.closePanel();
                    }
                }

                Connections {
                    target: wallpaperSelectorLoader.item
                    function onWallpaperApplied(path) {
                        root.closePanel();
                    }
                }

                UiText {
                    anchors.centerIn: parent
                    visible: root.launchError.length > 0
                    text: root.launchError
                    color: Theme.error
                    font.pixelSize: Tokens.fontMedium
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    width: Math.min(parent.width - 40, 420)
                }
            }

            Item {
                id: commandConfirmationOverlay
                anchors.fill: parent
                anchors.margins: -outerSurface.padding
                visible: root.visible && root.commandConfirmationRequired
                z: 1000

                Rectangle {
                    anchors.fill: parent
                    color: Theme.tint(Theme.background, 0.82)
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: {}
                    }
                }

                Rectangle {
                    width: Math.min(parent.width - 36, 480)
                    height: 204
                    anchors.centerIn: parent
                    color: Theme.surface
                    border.width: Tokens.borderWidth
                    border.color: Theme.error

                    Column {
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 10

                        UiText {
                            width: parent.width
                            text: "Confirm command"
                            font.pixelSize: Tokens.fontHeadline
                        }

                        UiText {
                            width: parent.width
                            text: "This command may modify system files, require privileges, or stop services. Continue only if you understand its effect."
                            color: Theme.secondaryText
                            font.pixelSize: Tokens.fontBody
                            wrapMode: Text.Wrap
                        }

                        UiText {
                            width: parent.width
                            text: root.pendingCommandText
                            color: Theme.error
                            font.pixelSize: Tokens.fontBody
                            elide: Text.ElideRight
                        }

                        Row {
                            anchors.right: parent.right
                            spacing: 8

                            SoftButton {
                                implicitHeight: 36
                                label: "Cancel"
                                onClicked: {
                                    root.commandConfirmationRequired = false;
                                    searchInput.forceActiveFocus();
                                }
                            }

                            SoftButton {
                                implicitHeight: 36
                                label: "Run in Kitty"
                                variant: "accent"
                                accent: Theme.error
                                onClicked: root.executePendingCommand()
                            }
                        }
                    }
                }
            }
        }
    }
}
