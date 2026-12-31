import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.components
import qs.config
import qs.core
import qs.services
import qs.style

// The dock: out of sight below the bottom edge until the pointer gets there. The pinned
// applications (dock.pinned), the open ones after them and, on its own at the end, the file
// manager.
PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    readonly property string screenName: root.modelData.name
    readonly property bool covered: Screens.fullscreenOn(root.screenName)
    readonly property bool vacant: Screens.emptyOn(root.screenName)

    readonly property int cornerSize: 14
    readonly property int iconSize: 46
    readonly property int handleWidth: Math.min(560, root.modelData.width)

    property bool open: false

    // .desktop entries; reading the application list makes this follow what gets installed
    readonly property var pinned: {
        const found = [];
        if (DesktopEntries.applications.values.length === 0)
            return found;
        Settings.values["dock.pinned"].forEach(function(name) {
            const entry = Applications.entryOf(name);
            if (entry && found.indexOf(entry) < 0)
                found.push(entry);
        });
        return found;
    }
    readonly property var fileManager: {
        const entry = Applications.entryOf(Host.apps.fileManager);
        return root.pinned.indexOf(entry) >= 0 ? entry : null;
    }

    // what's open and isn't pinned; a window without a .desktop entry stands for itself
    readonly property var others: {
        const found = [];
        Applications.windows.forEach(function(window) {
            if (root.pinned.some(function(entry) { return Applications.windowsOf(entry).indexOf(window) >= 0; }))
                return;
            const entry = Applications.entryOf(window.appId);
            const key = entry ? entry.id : "window:" + window.appId;
            if (!found.some(function(item) { return item.key === key; }))
                found.push({ key: key, entry: entry, window: window });
        });
        return found;
    }

    readonly property var items: root.pinned.filter(function(entry) { return entry !== root.fileManager; })
        .map(function(entry) { return { key: entry.id, entry: entry, window: null }; })
        .concat(root.others)

    function item(key) {
        const last = root.fileManager ? [{ key: root.fileManager.id, entry: root.fileManager, window: null }] : [];
        return root.items.concat(last).find(function(item) { return item.key === key; }) || null;
    }

    function windowsOf(item) {
        if (!item)
            return [];
        return item.entry ? Applications.windowsOf(item.entry)
            : Applications.windows.filter(function(window) { return window.appId === item.window.appId; });
    }

    // focuses what's open, starts what isn't
    function activate(key) {
        const item = root.item(key);
        if (item && item.entry)
            Applications.focusOrLaunch(item.entry);
        else if (item)
            item.window.activate();
    }

    anchors.bottom: true
    // room for the names, which stick out of the shape
    implicitWidth: Math.min(root.modelData.width, Math.max(root.handleWidth, shape.width + 160))
    implicitHeight: 130
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    // gone, not just out of sight, under a fullscreen application (see NotchWindow); the
    // wallpaper carousel covers the screen too
    visible: !root.covered && !Windows.wallpaperOpen
    onVisibleChanged: if (!root.visible) root.open = false

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell:dock"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {
        item: handle

        Region {
            item: root.open ? reach : null
        }
    }

    Component.onCompleted: Screens.register(root.screenName, "dock", root)
    Component.onDestruction: Screens.unregister(root.screenName, "dock", root)

    // the launcher or a panel opened
    Connections {
        target: Popups

        function onActiveChanged() {
            if (Popups.active)
                root.open = false;
        }
    }

    Timer {
        id: closeDelay
        interval: 180
        onTriggered: root.open = false
    }

    Item {
        anchors.fill: parent

        HoverHandler {
            id: hover
            onHoveredChanged: {
                if (hover.hovered) {
                    closeDelay.stop();
                    root.open = true;
                } else {
                    closeDelay.restart();
                }
            }
        }

        // where the pointer brings the dock up. Over windows it's only the very edge, so it
        // takes no clicks from them
        Item {
            id: handle
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: root.handleWidth
            height: root.vacant ? 12 : 2
        }

        // where the pointer keeps it up: the magnified icons stick out a little
        Item {
            id: reach
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: shape.width
            height: shape.height + 8
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            width: 36
            height: 4
            radius: 2
            color: Theme.tint(Theme.wallpaperText, 0.69)
            opacity: root.vacant && !root.open ? 1 : 0

            Behavior on opacity { FadeAnimation {} }
        }

        Rectangle {
            id: shape

            // 0 is up, 1 is out of sight
            property real hidden: root.open ? 0 : 1
            Behavior on hidden { MoveAnimation {} }

            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - height + shape.hidden * (height + 24)
            width: row.width + 26
            height: root.iconSize + 21
            topLeftRadius: 22
            topRightRadius: 22
            color: Theme.background
            visible: shape.hidden < 1

            Behavior on color { ColorFade {} }

            ConcaveCorner {
                x: -width
                anchors.bottom: parent.bottom
                radius: root.cornerSize
                color: shape.color
                flipY: true
            }

            ConcaveCorner {
                x: parent.width
                anchors.bottom: parent.bottom
                radius: root.cornerSize
                color: shape.color
                flipX: true
                flipY: true
            }

            Row {
                id: row
                x: 13
                y: 9
                spacing: 12

                // where the pointer is on the row, for the magnification
                readonly property real pointer: hover.hovered && root.open
                    ? hover.point.position.x - shape.x - row.x
                    : -1000

                DockItem {
                    size: root.iconSize
                    pointer: row.pointer
                    name: "Apps"
                    grid: true
                    onClicked: {
                        const launcher = Screens.focused("launcher");
                        if (!launcher)
                            return;
                        Popups.closeActive(launcher);
                        launcher.openWithQuery(" ");
                    }
                }

                Repeater {
                    // by key, so an icon stays put while others come and go
                    model: ScriptModel {
                        values: root.items.map(function(item) { return item.key; })
                    }

                    delegate: DockItem {
                        id: application

                        required property string modelData
                        readonly property var item: root.item(application.modelData)

                        size: root.iconSize
                        pointer: row.pointer
                        name: application.item ? Applications.nameOf(application.item.entry, application.item.window) : ""
                        icon: application.item && application.item.entry ? application.item.entry.icon : ""
                        running: root.windowsOf(application.item).length > 0
                        onClicked: root.activate(application.modelData)
                    }
                }

                Item {
                    width: 1
                    height: root.iconSize
                    visible: !!root.fileManager

                    Rectangle {
                        y: 3
                        width: 1
                        height: 40
                        color: Theme.line
                    }
                }

                DockItem {
                    visible: !!root.fileManager
                    size: root.iconSize
                    pointer: row.pointer
                    name: root.fileManager ? root.fileManager.name : ""
                    icon: root.fileManager ? root.fileManager.icon : ""
                    running: !!root.fileManager && Applications.windowsOf(root.fileManager).length > 0
                    onClicked: root.activate(root.fileManager.id)
                }
            }
        }
    }
}
