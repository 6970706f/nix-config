import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import qs.components
import qs.config
import qs.core
import qs.services
import qs.style
import "ApplicationSearch.js" as ApplicationSearch
import "CommandParser.js" as CommandParser
import "QueryModes.js" as QueryModes

// The launcher: a field with round buttons that, once something is typed, widens and shows
// results. What a query means is decided in QueryModes.js; this file holds the state, runs what
// is chosen and draws it.
PanelWindow {
    id: root

    property var anchorWindow: null
    property bool open: false

    property real progress: root.open ? 1 : 0
    Behavior on progress { MoveAnimation {} }

    screen: root.anchorWindow ? root.anchorWindow.screen : null
    visible: root.open || root.progress > 0
    color: "transparent"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    mask: Region {
        width: root.open ? root.width : 0
        height: root.open ? root.height : 0
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:launcher"
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property int fieldHeight: 56
    readonly property int restingWidth: 272 // of the field, with the buttons next to it
    readonly property int listWidth: 680
    readonly property int clipboardWidth: 980
    readonly property int pageRows: 8

    property string searchQuery: ""
    property int selectedIndex: 0
    property bool shiftHeld: false
    property string launchError: ""
    property bool commandConfirmationRequired: false
    property var pendingCommandArgs: []
    property string pendingCommandText: ""

    readonly property string homeDirectory: String(Quickshell.env("HOME") || "")
    readonly property string terminalLabel: root.commandLabel(Host.apps.terminal)
    readonly property string editorLabel: Host.apps.editor === "code" ? "VS Code" : root.commandLabel(Host.apps.editor)
    readonly property string fileManagerLabel: root.commandLabel(Host.apps.fileManager)

    readonly property var allApplications: [...DesktopEntries.applications.values].filter(function(entry) {
        return entry && !entry.noDisplay && (entry.name || entry.id);
    })
    readonly property var actions: QueryModes.actions(Session.actions).filter(function(action) {
        return action.key !== "bluetooth" || !!BluetoothService.adapter;
    })

    // evaluated once per query; the mode and the result list both read it
    readonly property var calculation: Calculator.tryCalculate(root.searchQuery.trim())

    // { mode, terms }: which mode the query is in (QueryModes.classify) and the query
    // without its prefix
    readonly property var query: QueryModes.classify(root.searchQuery, root.calculation)
    readonly property string queryMode: root.query.mode
    readonly property bool typed: root.queryMode !== "empty"
    readonly property bool clipboardMode: root.queryMode === "clipboard"

    // in "/", what comes before the last slash is a folder to be in
    readonly property var path: root.queryMode === "files" ? QueryModes.pathQuery(root.query.terms, root.homeDirectory) : null
    readonly property bool insideFolder: root.path !== null && folder.entries.length > 0

    readonly property var results: {
        // the mode and the terms from the same query: queryMode may still have the previous one's
        const query = root.query;
        const terms = query.terms;
        switch (query.mode) {
        case "empty":
        case "clipboard": // its selector lists the items
            return [];
        case "all":
            return QueryModes.grouped([["Apps", ApplicationSearch.sortByUsage(root.allApplications, LauncherHistory.launchCounts)
                .map(ApplicationSearch.applicationResult)]]);
        case "resolution":
            return QueryModes.resolutionResults(Displays.monitor(Screens.focusedName), terms);
        case "command":
            return QueryModes.commandResults(terms, root.terminalLabel);
        case "web":
            return QueryModes.webResults(terms, root.buildSearchUrl(terms));
        case "github":
            return QueryModes.githubResults(terms);
        case "calculator":
            return QueryModes.calculatorResults(terms,
                root.calculation === null ? null : Calculator.formatNumber(root.calculation));
        }

        const options = {
            history: LauncherHistory.usageHistory,
            homeDirectory: root.homeDirectory,
            now: Date.now()
        };
        if (query.mode !== "files")
            return QueryModes.searchGroups(
                ApplicationSearch.rankResults(root.allApplications, [], terms.toLowerCase(), options), root.actions, terms);
        if (root.insideFolder)
            return QueryModes.fileGroups(folder.entries.filter(function(entry) {
                return entry.name.toLowerCase().includes(root.path.filter);
            }), false);
        if (terms.length === 0)
            return QueryModes.grouped([["Recent folders", root.recentFolders()]]);
        return QueryModes.fileGroups(ApplicationSearch.rankResults([], FileIndex.entries, terms.toLowerCase(), options), true);
    }

    readonly property var selectedItem: root.results[root.selectedIndex] || null
    readonly property bool folderSelected: !!root.selectedItem && root.selectedItem.type === "directory"
    readonly property bool fileSelected: root.folderSelected || (!!root.selectedItem && root.selectedItem.type === "file")

    // what's marked in the names
    readonly property string match: {
        if (root.queryMode === "search")
            return root.query.terms.toLowerCase();
        if (root.queryMode !== "files")
            return "";
        return root.path ? root.path.filter : root.query.terms.toLowerCase();
    }

    FolderListing {
        id: folder
        directory: root.open && root.path ? root.path.directory : ""
    }

    // the folders opened from here before, then the ones that are searched
    function recentFolders() {
        const used = LauncherHistory.usageHistory.filter(function(item) { return item.type === "file" && item.isDirectory; })
            .map(function(item) { return item.path; });
        return used.concat(FileIndex.directories.filter(function(path) { return used.indexOf(path) < 0; }))
            .slice(0, 7).map(function(path) { return ApplicationSearch.fileResult(path, true); });
    }

    // "kitty" -> "Kitty"
    function commandLabel(command) {
        return command.charAt(0).toUpperCase() + command.slice(1);
    }

    function shortPath(path) {
        return path === root.homeDirectory || path.startsWith(root.homeDirectory + "/")
            ? "~" + path.slice(root.homeDirectory.length)
            : path;
    }

    function parentOf(path) {
        return path.slice(0, path.lastIndexOf("/")) || "/";
    }

    // the right side of a row: what Enter does to the selected file, where the others are
    function detailsFor(item, selected) {
        if (item.type !== "directory" && item.type !== "file")
            return item.details || "";
        if (!selected)
            return root.shortPath(root.parentOf(item.path));
        if (item.type === "directory")
            return "Open in " + (root.shiftHeld ? root.fileManagerLabel : root.editorLabel);
        return root.shiftHeld ? "Show in " + root.fileManagerLabel : "Open";
    }

    // --- running what's chosen ---------------------------------------------------------------

    // runs a command and closes; what can't be started stays on screen with the reason
    function launch(command, failure, workingDirectory) {
        try {
            Quickshell.execDetached(workingDirectory
                ? { command: command, workingDirectory: workingDirectory }
                : { command: command });
        } catch (error) {
            console.error("AppLauncher:", command[0], "failed:", error);
            root.launchError = failure;
            return false;
        }
        root.closePanel();
        return true;
    }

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
        const args = root.pendingCommandArgs;
        if (!args || args.length === 0)
            return;
        root.commandConfirmationRequired = false;
        root.launch(CommandParser.commandRunsDirectly(args)
            ? args
            // the class puts it in the middle of the screen (Hyprland rule "launcher-command")
            : [Host.apps.terminal, "--class", "quickshell-command", "--hold", "-e"].concat(args),
            "Unable to launch this command or action. Check the Quickshell log.", root.homeDirectory);
    }

    function buildSearchUrl(terms) {
        const encoded = encodeURIComponent(String(terms || "").trim());
        const template = Settings.values["launcher.searchUrl"] || "https://www.google.com/search?q=%s";
        return template.indexOf("%s") >= 0
            ? template.replace("%s", encoded)
            : template + encoded;
    }

    function launchApplication(entry) {
        if (!entry.command || entry.command.length === 0) {
            root.launchError = "No launch command is available for this application.";
            console.warn("AppLauncher: no parsed command for", entry.name || entry.id);
            return;
        }
        if (root.launch(entry.command, "Unable to launch " + (entry.name || "this application") + ". Check qs log.",
                entry.workingDirectory))
            LauncherHistory.recordHistory("app", entry);
    }

    function openFolder(item, command) {
        if (root.launch([command, String(item.path)], "Unable to open this folder with " + command + ".", ""))
            LauncherHistory.recordHistory("directory", item);
    }

    // the second choice for a file or folder: the file manager
    function showInFileManager(item) {
        root.openFolder(item.type === "directory" ? item : ApplicationSearch.fileResult(root.parentOf(item.path), true),
            Host.apps.fileManager);
    }

    function runAction(key) {
        if (key === "clipboard") {
            root.type("clip ");
            return;
        }
        root.closePanel();
        if (key.startsWith("session:")) {
            const action = key.slice("session:".length);
            // locking is the only one that needs no question
            if (action === "lock")
                Session.run(action);
            else
                Windows.openPower(action);
            return;
        }
        switch (key) {
        case "settings": Windows.openSettings(""); break;
        case "displays":
        case "network":
        case "sound": Windows.openSettings(key); break;
        case "theme": Theme.toggle(); break;
        case "wallpaper": Windows.openWallpaper(); break;
        case "silence": NotificationService.doNotDisturb = !NotificationService.doNotDisturb; break;
        case "system":
        case "bluetooth": Popups.toggle(Screens.focused("controlCenter"), key); break;
        case "calendar": Popups.toggle(Screens.focused("calendar")); break;
        }
    }

    function launchResult(item) {
        if (!item)
            return;
        switch (item.type) {
        case "app":
            root.launchApplication(item.entry);
            break;
        case "directory":
            root.openFolder(item, Host.apps.editor);
            break;
        case "file":
            if (root.launch([Quickshell.shellPath("scripts/xdg-open"), String(item.path)],
                    "Unable to open this item. Check that xdg-utils is installed.", ""))
                LauncherHistory.recordHistory("file", item);
            break;
        case "web":
            root.launch([Quickshell.shellPath("scripts/xdg-open"), String(item.url)],
                "Unable to open the default browser. Check that xdg-utils is installed.", "");
            break;
        case "find":
            root.type("/" + item.terms);
            break;
        case "action":
            root.runAction(item.key);
            break;
        case "calculator":
            Quickshell.clipboardText = String(item.result);
            root.closePanel();
            break;
        case "resolution":
            root.launchError = "";
            if (item.mode)
                root.launchError = Displays.apply(Screens.focusedName, item.mode);
            else
                Displays.reset();
            if (root.launchError.length === 0)
                root.closePanel();
            break;
        case "command":
            if (item.valid)
                root.executeCommand();
            else
                root.launchError = item.details;
            break;
        }
    }

    // --- moving around -----------------------------------------------------------------------

    function moveSelection(direction) {
        if (root.results.length === 0)
            return;
        root.selectedIndex = Math.max(0, Math.min(root.results.length - 1, root.selectedIndex + direction));
        resultsList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
        // with the first result, its title too
        if (root.selectedIndex === 0)
            resultsList.positionViewAtBeginning();
    }

    // replaces what's typed
    function type(text) {
        searchInput.text = text;
        searchInput.cursorPosition = text.length;
        searchInput.forceActiveFocus();
    }

    function openPanel() {
        if (!root.open) {
            root.launchError = "";
            root.selectedIndex = 0;
            root.shiftHeld = false;
            root.commandConfirmationRequired = false;
            searchInput.text = "";
            root.open = true;
            FileIndex.start();
            Displays.refresh();
        }
        Qt.callLater(function() {
            if (root.open)
                searchInput.forceActiveFocus();
        });
    }

    // opens with a query already typed (IPC: appLauncher open "clip", ">", "?" …)
    function openWithQuery(query) {
        // the carousel took the place of the list of wallpapers
        if (/^wall(\s|$)/.test(query)) {
            Windows.openWallpaper();
            return;
        }
        root.openPanel();
        root.type(query);
    }

    function closePanel() {
        root.open = false;
    }

    function togglePanel() {
        if (root.open)
            root.closePanel();
        else
            root.openPanel();
    }

    onOpenChanged: Popups.track(root, root.open)

    onSearchQueryChanged: {
        root.selectedIndex = 0;
        root.launchError = "";
        resultsList.positionViewAtBeginning();
    }

    onResultsChanged: root.selectedIndex = Math.max(0, Math.min(root.selectedIndex, root.results.length - 1))

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: root.open
        onActivated: root.closePanel()
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: root.closePanel()
    }

    component Surface: Rectangle {
        id: surface

        color: Theme.background

        RectangularShadow {
            anchors.fill: parent
            z: -1
            radius: surface.radius
            blur: 40
            offset.y: 12
            color: Theme.shadow
        }

        // swallows clicks on the surface so they don't reach the close area
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        }
    }

    component QuickButton: Rectangle {
        id: quickButton

        property string glyph: ""

        signal clicked()

        width: root.fieldHeight
        height: root.fieldHeight
        radius: height / 2
        color: quickMouse.containsMouse ? Theme.control : Theme.background

        Behavior on color { ColorFade {} }

        Icon {
            anchors.centerIn: parent
            text: quickButton.glyph
        }

        MouseArea {
            id: quickMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: quickButton.clicked()
        }
    }

    component Key: Rectangle {
        property alias text: keyLabel.text

        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: Math.max(22, Math.ceil(keyLabel.implicitWidth) + 14)
        height: 20
        radius: 6
        color: Theme.control

        UiText {
            id: keyLabel
            anchors.centerIn: parent
            font.pixelSize: Tokens.fontSmall
            font.weight: Tokens.weightMedium
        }
    }

    Item {
        id: panel

        readonly property int available: root.width - 24

        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(root.clipboardMode ? root.clipboardWidth : root.listWidth, panel.available)
        y: Math.round(root.height * 0.21) - 14 * (1 - root.progress)
        height: root.height - y
        opacity: root.progress

        Surface {
            id: field

            readonly property int buttonsWidth: buttons.width + 10

            x: root.typed ? 0 : (panel.width - width - field.buttonsWidth) / 2
            width: root.typed ? panel.width : root.restingWidth
            height: root.fieldHeight
            radius: height / 2

            Behavior on x { MoveAnimation {} }
            Behavior on width { MoveAnimation {} }

            Icon {
                id: modeIcon
                x: 20
                anchors.verticalCenter: parent.verticalCenter
                text: {
                    switch (root.queryMode) {
                    case "files": return Icons.folder;
                    case "command": return Icons.terminal;
                    case "web": return Icons.web;
                    case "github": return Icons.code;
                    case "calculator": return Icons.calculator;
                    case "resolution": return Icons.monitor;
                    case "clipboard": return Icons.clipboard;
                    }
                    return Icons.search;
                }
            }

            TextInput {
                id: searchInput
                anchors.left: modeIcon.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.rightMargin: 20
                height: parent.height
                color: Theme.text
                selectionColor: Theme.accent
                selectedTextColor: Theme.accentText
                font.family: Theme.fontFamily
                font.pixelSize: Tokens.fontHeadline
                renderType: Text.NativeRendering
                verticalAlignment: TextInput.AlignVCenter
                focus: true
                selectByMouse: true
                clip: true

                onTextChanged: {
                    root.commandConfirmationRequired = false;
                    root.searchQuery = text;
                }

                Keys.onReleased: function(event) {
                    if (event.key === Qt.Key_Shift)
                        root.shiftHeld = false;
                }

                Keys.onPressed: function(event) {
                    const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                    const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
                    const isEnter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                    const isDown = event.key === Qt.Key_Down || event.key === Qt.Key_Tab
                        || (ctrl && (event.key === Qt.Key_N || event.key === Qt.Key_J));
                    const isUp = event.key === Qt.Key_Up || event.key === Qt.Key_Backtab
                        || (ctrl && (event.key === Qt.Key_P || event.key === Qt.Key_K));
                    const selector = root.clipboardMode ? clipboardLoader.item : null;

                    if (event.key === Qt.Key_Shift) {
                        root.shiftHeld = true;
                        return;
                    }
                    event.accepted = true;
                    if (isEnter) {
                        if (root.commandConfirmationRequired)
                            root.executePendingCommand();
                        else if (selector)
                            selector.applySelected();
                        else if (shift && root.fileSelected)
                            root.showInFileManager(root.selectedItem);
                        else
                            root.launchResult(root.selectedItem);
                    } else if (selector && event.key === Qt.Key_Delete) {
                        selector.deleteSelected();
                    } else if (event.key === Qt.Key_Tab && root.folderSelected) {
                        root.type(QueryModes.folderQuery(root.selectedItem.path, root.homeDirectory));
                    } else if (isDown && !root.typed) {
                        // nothing typed: every application
                        root.type(" ");
                    } else if (isDown || isUp) {
                        if (selector)
                            selector.moveSelection(isDown ? 1 : -1);
                        else
                            root.moveSelection(isDown ? 1 : -1);
                    } else if (!selector && event.key === Qt.Key_PageDown) {
                        root.moveSelection(root.pageRows);
                    } else if (!selector && event.key === Qt.Key_PageUp) {
                        root.moveSelection(-root.pageRows);
                    } else {
                        event.accepted = false;
                    }
                }

                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: searchInput.text.length === 0
                    text: "Search"
                    color: Theme.secondaryText
                    font.pixelSize: Tokens.fontHeadline
                }
            }
        }

        Row {
            id: buttons
            x: field.x + field.width + 10
            spacing: 10
            opacity: root.typed ? 0 : 1
            visible: opacity > 0

            Behavior on opacity { FadeAnimation {} }

            QuickButton {
                glyph: Icons.apps
                onClicked: root.type(" ")
            }

            QuickButton {
                glyph: Icons.folder
                onClicked: root.type("/")
            }

            QuickButton {
                glyph: Icons.wallpaper
                onClicked: Windows.openWallpaper()
            }

            QuickButton {
                glyph: Icons.monitor
                onClicked: Windows.openSettings("displays")
            }

            QuickButton {
                glyph: Icons.appearance
                onClicked: Theme.toggle()
            }
        }

        Surface {
            id: list

            readonly property int padding: 8
            readonly property int maximumHeight: root.height * 0.79 - 100
            readonly property int footerHeight: footer.visible ? footer.height + list.padding : 0
            // rows are 46 high, plus 30 for each title
            readonly property int rowsHeight: root.results.reduce(function(total, item, index) {
                return total + Tokens.rowHeight + (list.titleAt(index).length > 0 ? 30 : 0);
            }, 0)

            function titleAt(index) {
                const group = root.results[index] ? root.results[index].group || "" : "";
                const previous = index > 0 && root.results[index - 1] ? root.results[index - 1].group || "" : "";
                return group === previous ? "" : group;
            }

            y: root.fieldHeight + 10
            width: parent.width
            height: {
                if (root.clipboardMode)
                    return Math.min(560, list.maximumHeight);
                if (message.visible || confirmation.visible)
                    return (message.visible ? message.height : confirmation.height) + list.padding * 2;
                return Math.min(list.rowsHeight + list.padding * 2 + list.footerHeight, list.maximumHeight);
            }
            radius: Tokens.radiusSheet
            visible: root.typed && opacity > 0
            opacity: root.typed ? 1 : 0

            Behavior on opacity { FadeAnimation {} }

            ListView {
                id: resultsList
                x: list.padding
                y: list.padding
                width: parent.width - list.padding * 2
                height: parent.height - list.padding * 2 - list.footerHeight
                visible: !message.visible && !confirmation.visible && !root.clipboardMode
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                // not a ScriptModel: a row's height depends on its place (the titles), and a
                // ListView whose rows change height while it moves and removes them leaves some
                // behind, drawn over the others
                model: root.results
                // new results for the same query start at the top again
                onModelChanged: resultsList.positionViewAtIndex(root.selectedIndex, ListView.Contain)

                delegate: ResultRow {
                    id: resultRow

                    width: resultsList.width
                    group: list.titleAt(resultRow.index)
                    selected: resultRow.index === root.selectedIndex
                    details: root.detailsFor(resultRow.modelData, resultRow.selected)
                    match: root.match
                    onClicked: {
                        root.selectedIndex = resultRow.index;
                        root.launchResult(resultRow.modelData);
                    }
                    // the selection follows the pointer when it moves, not when the list scrolls
                    // under it
                    onPointed: {
                        if (hover.moved())
                            root.selectedIndex = resultRow.index;
                    }
                }
            }

            HoverHandler {
                id: hover

                property point last: Qt.point(-1, -1)

                function moved() {
                    const now = hover.point.scenePosition;
                    const changed = hover.last.x >= 0 && (now.x !== hover.last.x || now.y !== hover.last.y);
                    hover.last = Qt.point(now.x, now.y);
                    return changed;
                }

                onHoveredChanged: if (!hover.hovered) hover.last = Qt.point(-1, -1)
            }

            // nothing found, or what went wrong
            UiText {
                id: message
                x: 24
                y: list.padding
                width: parent.width - 48
                visible: !root.clipboardMode && !root.commandConfirmationRequired && text.length > 0
                topPadding: 22
                bottomPadding: 22
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                color: Theme.secondaryText
                font.pixelSize: Tokens.fontBody
                text: {
                    if (root.launchError.length > 0)
                        return root.launchError;
                    if (root.results.length > 0 || !root.typed)
                        return "";
                    if (root.queryMode === "web" || root.queryMode === "github")
                        return "Type what to search for";
                    if (root.queryMode === "resolution")
                        return "No such resolution";
                    if (root.queryMode === "files" && !FileIndex.ready)
                        return "Looking for files…";
                    return "Nothing matches “" + root.query.terms + "”"
                        + (root.queryMode === "files" ? " in the searched folders" : "");
                }
            }

            Column {
                id: confirmation
                x: 16
                y: list.padding
                width: parent.width - 32
                visible: root.commandConfirmationRequired
                topPadding: 8
                bottomPadding: 8
                spacing: 10

                Row {
                    spacing: 10

                    Icon {
                        text: Icons.error
                    }

                    UiText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Run this command?"
                        font.pixelSize: Tokens.fontXLarge
                        font.weight: Tokens.weightMedium
                    }
                }

                Rectangle {
                    width: parent.width
                    height: commandText.implicitHeight + 20
                    radius: Tokens.radiusField
                    color: Theme.card

                    UiText {
                        id: commandText
                        x: 12
                        y: 10
                        width: parent.width - 24
                        text: root.pendingCommandText
                        textFormat: Text.PlainText
                        wrapMode: Text.WrapAnywhere
                        maximumLineCount: 4
                        elide: Text.ElideRight
                    }
                }

                UiText {
                    width: parent.width
                    text: "It may change system files, ask for privileges or stop services. Enter runs it."
                    color: Theme.secondaryText
                    font.pixelSize: Tokens.fontBody
                    wrapMode: Text.Wrap
                }

                Row {
                    anchors.right: parent.right
                    spacing: 8

                    SoftButton {
                        label: "Cancel"
                        onClicked: {
                            root.commandConfirmationRequired = false;
                            searchInput.forceActiveFocus();
                        }
                    }

                    SoftButton {
                        label: "Run in " + root.terminalLabel
                        variant: "accent"
                        onClicked: root.executePendingCommand()
                    }
                }
            }

            Loader {
                id: clipboardLoader
                anchors.fill: parent
                anchors.margins: 16
                active: root.open && root.clipboardMode
                sourceComponent: ClipboardSelector {
                    filterText: root.clipboardMode ? root.query.terms : ""
                    onCopied: root.closePanel()
                }
            }

            // what the keys do to the selected file
            Rectangle {
                id: footer
                anchors.bottom: parent.bottom
                width: parent.width
                height: 40
                visible: root.queryMode === "files" && resultsList.visible
                color: Theme.card
                bottomLeftRadius: list.radius
                bottomRightRadius: list.radius

                Row {
                    x: 20
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 7

                    Key {
                        text: "Enter"
                    }

                    UiText {
                        rightPadding: 15
                        text: root.folderSelected ? root.editorLabel : "Open"
                        color: root.shiftHeld ? Theme.secondaryText : Theme.text
                        font.pixelSize: Tokens.fontSmall
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Key {
                        text: "Shift"
                    }

                    Key {
                        text: "Enter"
                    }

                    UiText {
                        rightPadding: 15
                        text: root.fileManagerLabel
                        color: root.shiftHeld ? Theme.text : Theme.secondaryText
                        font.pixelSize: Tokens.fontSmall
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Key {
                        text: "Tab"
                        opacity: root.folderSelected ? 1 : Tokens.disabledOpacity
                    }

                    UiText {
                        text: "Go into folder"
                        color: Theme.secondaryText
                        opacity: root.folderSelected ? 1 : Tokens.disabledOpacity
                        font.pixelSize: Tokens.fontSmall
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }
}
