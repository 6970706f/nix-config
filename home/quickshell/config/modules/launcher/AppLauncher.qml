import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick
import QtQuick.Controls
import qs.components
import qs.modules.bar
import qs.services
import "ApplicationSearch.js" as ApplicationSearch
import "CommandParser.js" as CommandParser

// Composition and flow of the launcher: query modes, launching and the panel.
// Ranking lives in ApplicationSearch.js, command parsing in CommandParser.js,
// favorites/history in LauncherState and the file index in FileSearchService.
BarPopup {
    id: root

    readonly property int maxWidth: 1080
    readonly property int maxHeight: 740
    readonly property int outerMargin: 12

    property string searchQuery: ""
    property int selectedIndex: 0
    readonly property var selectedDirectory: {
        if (root.searchQuery.trim().length === 0 || root.selectorMode)
            return null;
        const item = root.searchResults[root.selectedIndex];
        return item && item.type === "directory" ? item : null;
    }
    property string launchError: ""
    property var categoryFilter: []
    property bool applyingQuickSearch: false
    property bool commandConfirmationRequired: false
    property var pendingCommandArgs: []
    property string pendingCommandText: ""

    readonly property var favoriteIds: launcherState.favoriteIds
    readonly property bool fileIndexReady: fileSearch.ready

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

    readonly property var topApplications: ApplicationSearch.topApplications(
        root.allApplications,
        root.usageSortedApplications,
        launcherState.favoriteIds,
        launcherState.usageHistory,
        6
    )

    readonly property var quickSearches: [
        { label: "Development", icon: "", categories: ["Development"] },
        { label: "Internet", icon: "", categories: ["Network", "WebBrowser"] },
        { label: "Settings", icon: "", categories: ["Settings", "System"] },
        { label: "Multimedia", icon: "", categories: ["AudioVideo", "Audio", "Video"] },
        { label: "Utilities", icon: "", categories: ["Utility"] },
        { label: "Games", icon: "", categories: ["Game"] }
    ]

    readonly property var filteredApplications: ApplicationSearch.filterApplications(
        root.allApplications,
        root.usageSortedApplications,
        root.searchQuery.trim().toLowerCase(),
        root.categoryFilter
    )

    readonly property var searchResults: {
        const rawQuery = root.searchQuery.trim();
        if (rawQuery.length === 0)
            return [];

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
                    ? (CommandParser.commandRunsDirectly(parsed.args)
                        ? "System action · Enter executes directly, without a terminal or shell"
                        : "Command · Enter runs in Kitty without a shell")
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
                name: "Search the web for “" + terms + "”",
                icon: "web-browser",
                details: "Web search · Enter opens the default browser",
                url: root.buildSearchUrl(terms)
            }];
        }
        if (mode === "github") {
            const terms = rawQuery.replace(/^github\s+/i, "").trim();
            return [{
                type: "web",
                id: "github:" + terms,
                name: "Search GitHub for “" + terms + "”",
                icon: "github",
                details: "GitHub search · Enter opens github.com",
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
                details: "Calculator result · Enter copies the result",
                result: Calculator.formatNumber(value)
            }];
        }

        return ApplicationSearch.rankResults(
            root.filteredApplications,
            root.categoryFilter.length === 0 ? fileSearch.entries : [],
            rawQuery.toLowerCase(),
            {
                history: launcherState.usageHistory,
                favoriteIds: launcherState.favoriteIds,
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
                details: info.name + (mode.key === current ? " · Current" : " · Enter applies this mode"),
                commandArgs: [info.name, mode.width + "x" + mode.height + "@" + mode.refresh.toFixed(2), String(info.scale)]
            };
        });
        results.unshift({
            type: "resolution",
            id: "resolution:default",
            name: "Default resolution",
            icon: "video-display",
            details: "All monitors · Enter restores the Hyprland config",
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

    function categoryApplicationCount(searchItem) {
        return root.allApplications.filter(function(entry) {
            return ApplicationSearch.matchesCategories(entry, searchItem.categories || []);
        }).length;
    }

    function applyQuickSearch(searchItem) {
        root.applyingQuickSearch = true;
        root.categoryFilter = searchItem.categories;
        searchInput.text = searchItem.label;
        root.searchQuery = searchItem.label;
        root.selectedIndex = 0;
        root.launchError = "";
        root.applyingQuickSearch = false;
        searchInput.forceActiveFocus();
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

    function launchTopApplication(index) {
        if (index < 0 || index >= root.topApplications.length)
            return;
        root.launchResult(root.topApplications[index]);
    }

    function moveSelection(direction) {
        const count = root.searchQuery.trim().length > 0
            ? root.searchResults.length
            : root.allApplications.length;
        if (count === 0) {
            root.selectedIndex = 0;
            return;
        }
        root.selectedIndex = Math.max(0, Math.min(count - 1, root.selectedIndex + direction));
        if (root.searchQuery.trim().length > 0)
            resultsList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
        else
            allAppsGrid.positionViewAtIndex(root.selectedIndex, GridView.Contain);
    }

    function toggleSelectedFavorite() {
        if (root.searchQuery.trim().length > 0) {
            const item = root.searchResults[root.selectedIndex];
            if (item && item.type === "app")
                launcherState.toggleFavorite(item);
        } else {
            const entry = root.allApplications[root.selectedIndex];
            if (entry)
                launcherState.toggleFavorite(entry);
        }
    }

    implicitWidth: root.anchorWindow && root.anchorWindow.screen
        ? Math.max(320, Math.min(root.maxWidth, root.anchorWindow.screen.width - 24))
        : root.maxWidth
    implicitHeight: root.anchorWindow && root.anchorWindow.screen
        ? Math.max(320, Math.min(
            root.maxHeight,
            root.anchorWindow.screen.height - root.anchorWindow.height
        ))
        : root.maxHeight

    anchor.rect.x: root.anchorWindow ? Math.round((root.anchorWindow.width - root.width) / 2) : root.outerMargin

    function openPanel() {
        if (root.visible) {
            Qt.callLater(function() { searchInput.forceActiveFocus(); });
            return;
        }

        root.launchError = "";
        root.selectedIndex = 0;
        root.categoryFilter = [];
        root.applyingQuickSearch = false;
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

    function closePanel() {
        if (!root.visible)
            return;

        root.visible = false;
        searchInput.text = "";
        root.searchQuery = "";
        root.categoryFilter = [];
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
        if (root.visible) {
            Qt.callLater(function() {
                if (root.visible) {
                    searchInput.forceActiveFocus();
                    searchInput.cursorPosition = searchInput.text.length;
                }
            });
        } else {
            searchInput.text = "";
            root.searchQuery = "";
            root.categoryFilter = [];
            root.selectedIndex = 0;
            root.launchError = "";
            root.applyingQuickSearch = false;
            root.commandConfirmationRequired = false;
        }
    }

    onSearchQueryChanged: {
        root.selectedIndex = 0;
        root.launchError = "";
    }

    onWallpaperFilterTextChanged: {
        if (wallpaperSelectorLoader.item)
            wallpaperSelectorLoader.item.filterText = root.wallpaperFilterText;
    }

    onClipboardFilterTextChanged: {
        if (clipboardSelectorLoader.item)
            clipboardSelectorLoader.item.filterText = root.clipboardFilterText;
    }

    onSearchResultsChanged: {
        if (root.searchResults.length === 0)
            root.selectedIndex = 0;
        else
            root.selectedIndex = Math.min(root.selectedIndex, root.searchResults.length - 1);
    }

    ScriptModel {
        id: allApplicationsModel
        objectProp: "id"
        values: root.allApplications
    }

    ScriptModel {
        id: topApplicationsModel
        objectProp: "id"
        values: root.topApplications
    }

    ScriptModel {
        id: filteredApplicationsModel
        objectProp: "id"
        values: root.searchResults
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

    readonly property int allAppsColumns: allAppsGrid.width >= 700 ? 6 : (allAppsGrid.width >= 460 ? 4 : 3)

    component AppTile: Item {
        id: tile

        required property var appData
        property bool selected: false
        property int iconSize: 40

        signal activated(var mouse)
        signal hoverStarted()

        Rectangle {
            anchors.fill: parent
            color: tile.selected
                ? Theme.tint(Theme.iris, 0.22)
                : (tileMouse.containsMouse ? Theme.surface : "transparent")

        }

        Icon {
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.top: parent.top
            anchors.topMargin: 6
            visible: tile.appData?.type !== "file" && tile.appData?.type !== "directory"
                && root.favoriteIds.indexOf(tile.appData?.id) >= 0
            text: Theme.icons.star
            color: Theme.iris
            font.pixelSize: 13
        }

        Column {
            anchors.centerIn: parent
            width: parent.width - 12
            spacing: 6

            IconImage {
                anchors.horizontalCenter: parent.horizontalCenter
                width: tile.iconSize
                height: tile.iconSize
                source: Quickshell.iconPath(
                    tile.appData?.icon || "application-x-executable",
                    "application-x-executable"
                )
                asynchronous: true
            }

            UiText {
                width: parent.width
                text: tile.appData?.name || tile.appData?.id || ""
                font.pixelSize: 11
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        MouseArea {
            id: tileMouse
            z: 10
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            preventStealing: true
            onEntered: tile.hoverStarted()
            onClicked: function(mouse) { tile.activated(mouse); }
        }
    }

    PanelSurface {
        id: outerSurface
        window: root
        accent: Theme.iris
        padding: 16

        Rectangle {
            id: searchBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 44
            color: Theme.surface
            border.width: 1
            border.color: searchInput.activeFocus ? Theme.iris : Theme.stroke

            Item {
                id: searchIcon
                anchors.left: parent.left
                anchors.leftMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                width: 32
                height: 32

                Icon {
                    anchors.centerIn: parent
                    text: root.queryMode === "command"
                        ? ">"
                        : (root.queryMode === "web" ? "?" : Theme.icons.search)
                    color: Theme.iris
                    font.pixelSize: 16
                }
            }

            UiText {
                anchors.left: searchInput.left
                anchors.right: searchInput.right
                anchors.verticalCenter: searchInput.verticalCenter
                text: "Search apps, files, wall, clip, res, calculations, web (? ...) or commands (> ...)"
                color: Theme.muted
                font.pixelSize: 15
                elide: Text.ElideRight
                visible: searchInput.text.length === 0
            }

            TextInput {
                id: searchInput
                anchors.left: searchIcon.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                color: Theme.text
                selectionColor: Theme.iris
                selectedTextColor: Theme.onAccent
                font.family: Theme.fontFamily
                font.weight: Theme.fontWeight
                font.pixelSize: 15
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
                    root.selectedIndex = 0;
                    root.launchError = "";
                    if (!root.applyingQuickSearch)
                        root.categoryFilter = [];
                }
    
                Keys.onPressed: function(event) {
                    if (root.commandConfirmationRequired
                        && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                        root.executePendingCommand();
                        event.accepted = true;
                    } else if (root.clipboardMode && event.key === Qt.Key_Delete) {
                        if (clipboardSelectorLoader.item)
                            clipboardSelectorLoader.item.deleteSelected();
                        event.accepted = true;
                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_D) {
                        root.toggleSelectedFavorite();
                        event.accepted = true;
                    } else if ((event.modifiers & Qt.ControlModifier)
                        && (event.modifiers & Qt.ShiftModifier)
                        && event.key === Qt.Key_Delete) {
                        launcherState.clearHistory();
                        event.accepted = true;
                    } else if ((event.modifiers & Qt.ControlModifier)
                        && root.searchQuery.trim().length === 0
                        && event.key >= Qt.Key_1 && event.key <= Qt.Key_6) {
                        root.launchTopApplication(event.key - Qt.Key_1);
                        event.accepted = true;
                    } else if ((event.modifiers & Qt.ShiftModifier)
                        && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        && root.selectedDirectory) {
                        root.openDirectory(root.selectedDirectory, Host.apps.fileManager);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (root.selectorMode && root.activeSelector)
                            root.activeSelector.applySelected();
                        else if (root.searchQuery.trim().length > 0)
                            root.launchResult(root.searchResults[root.selectedIndex]);
                        else
                            root.launchApplication(root.allApplications[root.selectedIndex]);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
                        if (root.selectorMode && root.activeSelector)
                            root.activeSelector.moveSelection(root.activeSelector.columns);
                        else {
                            const step = root.searchQuery.trim().length > 0
                                ? 1
                                : root.allAppsColumns;
                            root.moveSelection(step);
                        }
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
                        if (root.selectorMode && root.activeSelector)
                            root.activeSelector.moveSelection(-root.activeSelector.columns);
                        else {
                            const step = root.searchQuery.trim().length > 0
                                ? 1
                                : root.allAppsColumns;
                            root.moveSelection(-step);
                        }
                        event.accepted = true;
                    } else if (root.wallpaperMode && event.key === Qt.Key_Right) {
                        if (wallpaperSelectorLoader.item)
                            wallpaperSelectorLoader.item.moveSelection(1);
                        event.accepted = true;
                    } else if (root.wallpaperMode && event.key === Qt.Key_Left) {
                        if (wallpaperSelectorLoader.item)
                            wallpaperSelectorLoader.item.moveSelection(-1);
                        event.accepted = true;
                    } else if (root.searchQuery.trim().length === 0 && event.key === Qt.Key_Right) {
                        root.moveSelection(1);
                        event.accepted = true;
                    } else if (root.searchQuery.trim().length === 0 && event.key === Qt.Key_Left) {
                        root.moveSelection(-1);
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
                width: 46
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
            anchors.topMargin: 14
            clip: true

            Item {
                id: defaultHome
                anchors.fill: parent
                visible: root.searchQuery.trim().length === 0 && root.launchError.length === 0

                Rectangle {
                    id: categoryRail
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 208
                    color: Theme.surface

                    Column {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        spacing: 4

                        Item {
                            width: parent.width
                            height: 56

                            Column {
                                anchors.left: parent.left
                                anchors.leftMargin: 6
                                anchors.verticalCenter: parent.verticalCenter

                                UiText {
                                    text: "Applications"
                                    font.pixelSize: 20
                                }

                                UiText {
                                    text: root.allApplications.length + " installed"
                                    color: Theme.subtle
                                    font.pixelSize: 11
                                }
                            }
                        }

                        Repeater {
                            model: root.quickSearches

                            delegate: Rectangle {
                                id: quickSearchTile
                                required property var modelData
                                required property int index

                                width: parent.width
                                height: 42
                                color: quickSearchMouse.containsMouse ? Theme.raised : "transparent"

                                Item {
                                    id: quickSearchBadge
                                    x: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 30
                                    height: 30

                                    Icon {
                                        anchors.centerIn: parent
                                        text: quickSearchTile.modelData.icon
                                        color: Theme.subtle
                                        font.pixelSize: 14
                                    }
                                }

                                UiText {
                                    anchors.left: quickSearchBadge.right
                                    anchors.leftMargin: 10
                                    anchors.right: quickSearchCount.left
                                    anchors.rightMargin: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: quickSearchTile.modelData.label
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                }

                                UiText {
                                    id: quickSearchCount
                                    anchors.right: parent.right
                                    anchors.rightMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: String(root.categoryApplicationCount(quickSearchTile.modelData))
                                    color: Theme.subtle
                                    font.pixelSize: 11
                                }

                                MouseArea {
                                    id: quickSearchMouse
                                    z: 10
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton
                                    preventStealing: true
                                    onClicked: root.applyQuickSearch(quickSearchTile.modelData)
                                }
                            }
                        }
                    }

                    Column {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 16
                        spacing: 5

                        Repeater {
                            model: [
                                { key: "↑ ↓ ← → Tab", action: "Navigate" },
                                { key: "Enter", action: "Launch" },
                                { key: "Ctrl 1–6", action: "Quick pick" },
                                { key: "Ctrl D", action: "Favorite" },
                                { key: "Esc", action: "Close" }
                            ]

                            delegate: Item {
                                required property var modelData
                                width: parent.width
                                height: 18

                                UiText {
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: parent.modelData.action
                                    color: Theme.subtle
                                    font.pixelSize: 10
                                }

                                UiText {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: parent.modelData.key
                                    color: Theme.muted
                                    font.pixelSize: 10
                                }
                            }
                        }
                    }
                }

                UiText {
                    id: quickLaunchHeading
                    anchors.left: categoryRail.right
                    anchors.leftMargin: 18
                    anchors.top: parent.top
                    height: 22
                    text: "Favorites & recent"
                    font.pixelSize: 14
                }

                UiText {
                    anchors.right: parent.right
                    anchors.verticalCenter: quickLaunchHeading.verticalCenter
                    text: "Ctrl+Shift+Del clears history"
                    color: Theme.muted
                    font.pixelSize: 10
                }

                GridView {
                    id: topAppsGrid
                    anchors.top: quickLaunchHeading.bottom
                    anchors.left: quickLaunchHeading.left
                    anchors.right: parent.right
                    anchors.topMargin: 6
                    height: cellHeight * Math.ceil(root.topApplications.length / 6)
                    clip: true
                    cellWidth: width / 6
                    cellHeight: 100
                    model: topApplicationsModel
                    interactive: false
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Item {
                        id: topAppTile
                        required property var modelData
                        required property int index

                        width: topAppsGrid.cellWidth
                        height: topAppsGrid.cellHeight

                        AppTile {
                            anchors.fill: parent
                            anchors.margins: 3
                            appData: topAppTile.modelData
                            iconSize: 44
                            onActivated: function(mouse) {
                                if (mouse.button === Qt.RightButton) {
                                    if (topAppTile.modelData.type === "app")
                                        launcherState.toggleFavorite(topAppTile.modelData);
                                    else
                                        launcherState.removeHistoryItem(topAppTile.modelData);
                                } else {
                                    root.launchResult(topAppTile.modelData);
                                }
                            }
                        }
                    }
                }

                UiText {
                    id: allApplicationsHeading
                    anchors.left: quickLaunchHeading.left
                    anchors.top: topAppsGrid.bottom
                    anchors.topMargin: 8
                    height: 22
                    text: "All applications"
                    font.pixelSize: 14
                }

                GridView {
                    id: allAppsGrid
                    anchors.top: allApplicationsHeading.bottom
                    anchors.left: quickLaunchHeading.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.topMargin: 6
                    clip: true
                    cellWidth: width / root.allAppsColumns
                    cellHeight: 92
                    model: allApplicationsModel
                    currentIndex: root.selectedIndex
                    boundsBehavior: Flickable.StopAtBounds

                    delegate: Item {
                        id: allAppTile
                        required property var modelData
                        required property int index

                        width: allAppsGrid.cellWidth
                        height: allAppsGrid.cellHeight

                        AppTile {
                            anchors.fill: parent
                            anchors.margins: 3
                            appData: allAppTile.modelData
                            iconSize: 38
                            selected: allAppTile.index === root.selectedIndex
                            onHoverStarted: root.selectedIndex = allAppTile.index
                            onActivated: function(mouse) {
                                root.selectedIndex = allAppTile.index;
                                if (mouse.button === Qt.RightButton)
                                    launcherState.toggleFavorite(allAppTile.modelData);
                                else
                                    root.launchApplication(allAppTile.modelData);
                            }
                        }
                    }
                }
            }

            Item {
                id: resultsHeader
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 24
                visible: root.searchQuery.trim().length > 0 && !root.selectorMode && root.launchError.length === 0

                UiText {
                    anchors.left: parent.left
                    anchors.leftMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Search results"
                    font.pixelSize: 14
                }

                UiText {
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.searchResults.length + (root.searchResults.length === 1 ? " result" : " results")
                    color: Theme.subtle
                    font.pixelSize: 11
                }
            }

            ListView {
                id: resultsList
                anchors.top: resultsHeader.bottom
                anchors.topMargin: 8
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                visible: root.searchQuery.trim().length > 0
                    && !root.selectorMode
                    && root.searchResults.length > 0
                    && root.launchError.length === 0
                clip: true
                spacing: 4
                model: filteredApplicationsModel
                currentIndex: root.selectedIndex
                boundsBehavior: Flickable.StopAtBounds

                delegate: Item {
                    id: resultRow
                    required property var modelData
                    required property int index

                    readonly property bool isSelected: index === root.selectedIndex

                    width: resultsList.width
                    height: 62

                    Rectangle {
                        anchors.fill: parent
                        color: resultRow.isSelected
                            ? Theme.tint(Theme.iris, 0.2)
                            : (resultMouse.containsMouse ? Theme.surface : "transparent")
                    }

                    IconImage {
                        id: resultIcon
                        width: 34
                        height: 34
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        visible: resultRow.modelData.type === "app"
                        source: resultRow.modelData.type === "app"
                            ? Quickshell.iconPath(
                                resultRow.modelData.icon || "application-x-executable",
                                "application-x-executable"
                            )
                            : ""
                        asynchronous: true
                    }

                    LauncherIcon {
                        id: specialModeIcon
                        width: 30
                        height: 30
                        anchors.left: resultIcon.left
                        anchors.verticalCenter: parent.verticalCenter
                        visible: resultRow.modelData.type !== "app"
                        item: resultRow.modelData
                    }

                    Column {
                        anchors.left: resultIcon.right
                        anchors.leftMargin: 14
                        anchors.right: parent.right
                        anchors.rightMargin: resultRow.modelData.type === "app"
                            ? 48
                            : (directoryOpeners.visible ? directoryOpeners.width + 28 : 14)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        UiText {
                            width: parent.width
                            text: resultRow.modelData.name || resultRow.modelData.id
                            font.pixelSize: 14
                            elide: Text.ElideRight
                        }

                        UiText {
                            width: parent.width
                            text: resultRow.modelData.details || resultRow.modelData.genericName
                                || resultRow.modelData.comment || String((resultRow.modelData.categories || [])[0] || "Application")
                            color: Theme.subtle
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                    }

                    Row {
                        id: directoryOpeners
                        z: 11
                        anchors.right: parent.right
                        anchors.rightMargin: 14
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
                                width: openerContent.implicitWidth + 20
                                height: 30
                                color: openerMouse.containsMouse ? Theme.hover : Theme.raised

                                Row {
                                    id: openerContent
                                    anchors.centerIn: parent
                                    spacing: 6

                                    UiText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: openerChip.modelData.label
                                        font.pixelSize: 12
                                    }

                                    UiText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: openerChip.modelData.hint
                                        color: Theme.muted
                                        font.pixelSize: 10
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

                    Icon {
                        id: resultFavoriteIcon
                        z: 11
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        visible: resultRow.modelData.type === "app"
                        readonly property bool isFavorite: visible && root.favoriteIds.indexOf(resultRow.modelData.id) >= 0
                        text: isFavorite ? Theme.icons.star : Theme.icons.starOutline
                        color: isFavorite ? Theme.iris : Theme.muted
                        font.pixelSize: 18

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -5
                            cursorShape: Qt.PointingHandCursor
                            onClicked: launcherState.toggleFavorite(resultRow.modelData)
                        }
                    }

                    MouseArea {
                        id: resultMouse
                        z: 10
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        preventStealing: true
                        onEntered: root.selectedIndex = resultRow.index
                        onClicked: function(mouse) {
                            root.selectedIndex = resultRow.index;
                            if (mouse.button === Qt.RightButton) {
                                if (resultRow.modelData.type === "app")
                                    launcherState.toggleFavorite(resultRow.modelData);
                                else
                                    launcherState.removeHistoryItem(resultRow.modelData);
                            } else {
                                root.launchResult(resultRow.modelData);
                            }
                        }
                    }
                }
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

            Column {
                anchors.centerIn: parent
                spacing: 6
                visible: root.searchQuery.trim().length > 0
                    && !root.selectorMode
                    && root.searchResults.length === 0
                    && root.launchError.length === 0

                UiText {
                    width: mainContent.width - 40
                    text: "No results found"
                    font.pixelSize: 20
                    horizontalAlignment: Text.AlignHCenter
                }

                UiText {
                    width: mainContent.width - 40
                    text: root.fileIndexReady ? "Try another search or use ? for web, > for commands." : "Applications are ready; file indexing is still running."
                    color: Theme.subtle
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                }
            }

            Column {
                anchors.centerIn: parent
                spacing: 6
                visible: root.searchQuery.trim().length === 0
                    && root.allApplications.length === 0
                    && root.launchError.length === 0

                UiText {
                    width: mainContent.width - 40
                    text: "No applications found"
                    font.pixelSize: 20
                    horizontalAlignment: Text.AlignHCenter
                }

                UiText {
                    width: mainContent.width - 40
                    text: "Installed desktop entries will appear here."
                    color: Theme.subtle
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            UiText {
                anchors.centerIn: parent
                visible: root.launchError.length > 0
                text: root.launchError
                color: Theme.love
                font.pixelSize: 14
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
                color: Theme.tint(Theme.base, 0.82)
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
                border.width: 1
                border.color: Theme.love

                Column {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 10

                    UiText {
                        width: parent.width
                        text: "Confirm command"
                        font.pixelSize: 20
                    }

                    UiText {
                        width: parent.width
                        text: "This command may modify system files, require privileges, or stop services. Continue only if you understand its effect."
                        color: Theme.subtle
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }

                    UiText {
                        width: parent.width
                        text: root.pendingCommandText
                        color: Theme.love
                        font.pixelSize: 12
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
                            accent: Theme.love
                            onClicked: root.executePendingCommand()
                        }
                    }
                }
            }
        }
    }
}
